#!/usr/bin/env bats

setup() {
  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  TEST_TMP="$(mktemp -d)"
  BIN_DIR="$TEST_TMP/bin"
  mkdir -p "$BIN_DIR"
  export DATA_DIR="$TEST_TMP/data"
  export BIN_DIR
  export ARGOSBX_LIB_DIR="$REPO_ROOT/scripts"

  cat > "$BIN_DIR/xray" <<'SH'
#!/usr/bin/env bash
if env | grep -q '^SIGNAL_TOKEN='; then
  echo 'SIGNAL_TOKEN unexpectedly inherited by xray' >&2
  exit 91
fi
if [[ "$1" == x25519 ]]; then
  echo 'Password: BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB'
  exit 0
fi
if [[ "$1" == vlessenc ]]; then
  cat <<'EOF'
Authentication: X25519
  "decryption": "mlkem768x25519plus.native.600s.serversecret"
  "encryption": "mlkem768x25519plus.native.0rtt.clientpublic"
EOF
  exit 0
fi
if [[ "$1" == run && "$2" == -test ]]; then exit 0; fi
exit 0
SH
  cat > "$BIN_DIR/sing-box" <<'SH'
#!/usr/bin/env bash
[[ "$1" == check ]] && exit 0
exit 0
SH
  chmod +x "$BIN_DIR/xray" "$BIN_DIR/sing-box"
}

teardown() {
  rm -rf "$TEST_TMP"
}

@test "SIGNAL_URL rejects plain HTTP before config generation" {
  run env DATA_DIR="$DATA_DIR" SIGNAL_URL=http://signal.example/report bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid SIGNAL_URL"* ]]
}

@test "SIGNAL_TOKEN requires an HTTPS report endpoint" {
  run env DATA_DIR="$DATA_DIR" SIGNAL_TOKEN=abcdefgh SIGNAL_URL="" bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"SIGNAL_TOKEN requires SIGNAL_URL"* ]]
}

@test "SIGNAL_CA_BUNDLE must be readable" {
  run env DATA_DIR="$DATA_DIR" SIGNAL_URL=https://signal.example/report SIGNAL_CA_BUNDLE="$TEST_TMP/missing.pem" bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"SIGNAL_CA_BUNDLE is not readable"* ]]
}

@test "report helper rejects HTTP even when called directly" {
  run env SIGNAL_URL=http://signal.example/report SIGNAL_TOKEN_FILE="$TEST_TMP/token" bash "$REPO_ROOT/scripts/signal-report.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"SIGNAL_URL must use HTTPS"* ]]
}

@test "report helper keeps the bearer token out of curl arguments" {
  token_file="$TEST_TMP/token"
  printf '%s' 'abcdefgh1234' > "$token_file"
  cat > "$BIN_DIR/curl" <<'SH'
#!/usr/bin/env bash
while (($#)); do
  printf '%s\n' "$1" >> "$CURL_ARG_LOG"
  if [[ "$1" == --config ]]; then
    cp "$2" "$CURL_CONFIG_CAPTURE"
  fi
  shift
done
cat >/dev/null
SH
  chmod +x "$BIN_DIR/curl"
  run env PATH="$BIN_DIR:$PATH" SIGNAL_URL=https://signal.example/report SIGNAL_TOKEN_FILE="$token_file" \
    CURL_ARG_LOG="$TEST_TMP/curl-args" CURL_CONFIG_CAPTURE="$TEST_TMP/curl-config" \
    bash "$REPO_ROOT/scripts/signal-report.sh" <<< '{"ip":"203.0.113.1"}'
  [ "$status" -eq 0 ]
  ! grep -Fq 'abcdefgh1234' "$TEST_TMP/curl-args"
  grep -Fq 'Authorization: Bearer abcdefgh1234' "$TEST_TMP/curl-config"
}

@test "generate-only builds valid Xray JSON with Hysteria2 disabled" {
  key="$(printf 'A%.0s' {1..43})"
  run env DATA_DIR="$DATA_DIR" BIN_DIR="$BIN_DIR" ARGOSBX_LIB_DIR="$ARGOSBX_LIB_DIR" \
    HY2_PORT=0 REALITY_PORT=443 ARGO=0 SERVER_HOST=198.51.100.10 XRAY_DNS=localhost \
    HY2_PASSWORD=hy2-test-password-123 HY2_OBFS_PASSWORD=obfs-test-password-123 \
    REALITY_UUID=11111111-2222-4333-8444-555555555555 ARGO_UUID=66666666-7777-4888-8999-aaaaaaaaaaaa \
    REALITY_PRIVATE_KEY="$key" REALITY_SID=abcdef12 GENERATE_ONLY=1 \
    bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -eq 0 ]
  [ -s "$DATA_DIR/xray.json" ]
  [ ! -e "$DATA_DIR/sing-box.json" ]
  python3 -m json.tool "$DATA_DIR/xray.json" >/dev/null
  grep -q '^vless://' "$DATA_DIR/links.txt"
  grep -Fq '"decryption": "mlkem768x25519plus.native.600s.serversecret"' "$DATA_DIR/xray.json"
  grep -Fq 'encryption=mlkem768x25519plus.native.0rtt.clientpublic&flow=xtls-rprx-vision&security=reality' "$DATA_DIR/links.txt"
  ! grep -Fq 'encryption=none' "$DATA_DIR/links.txt"
  [ "$(cat "$DATA_DIR/secrets/reality_dec")" = 'mlkem768x25519plus.native.600s.serversecret' ]
  [ "$(cat "$DATA_DIR/secrets/reality_enc")" = 'mlkem768x25519plus.native.0rtt.clientpublic' ]
  [ "$(stat -c '%a' "$DATA_DIR/secrets/reality_dec")" = 600 ]
}

@test "SIGNAL_TOKEN is not inherited and its temporary file is removed in generate-only mode" {
  key="$(printf 'A%.0s' {1..43})"
  mkdir -p "$TEST_TMP/tmp"
  run env DATA_DIR="$DATA_DIR" BIN_DIR="$BIN_DIR" ARGOSBX_LIB_DIR="$ARGOSBX_LIB_DIR" TMPDIR="$TEST_TMP/tmp" \
    SIGNAL_URL=https://signal.example/report SIGNAL_TOKEN=abcdefgh1234 \
    HY2_PORT=0 REALITY_PORT=443 ARGO=0 SERVER_HOST=198.51.100.10 XRAY_DNS=localhost \
    HY2_PASSWORD=hy2-test-password-123 HY2_OBFS_PASSWORD=obfs-test-password-123 \
    REALITY_UUID=11111111-2222-4333-8444-555555555555 ARGO_UUID=66666666-7777-4888-8999-aaaaaaaaaaaa \
    REALITY_PRIVATE_KEY="$key" REALITY_SID=abcdef12 GENERATE_ONLY=1 \
    bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -eq 0 ]
  [ -z "$(find "$TEST_TMP/tmp" -type f -print -quit)" ]
}

@test "generate-only builds valid sing-box JSON when Hysteria2 is enabled" {
  run env DATA_DIR="$DATA_DIR" BIN_DIR="$BIN_DIR" ARGOSBX_LIB_DIR="$ARGOSBX_LIB_DIR" \
    HY2_PORT=443 REALITY_PORT=0 ARGO=0 SERVER_HOST=198.51.100.10 GENERATE_ONLY=1 \
    HY2_PASSWORD=hy2-test-password-123 HY2_OBFS_PASSWORD=obfs-test-password-123 \
    REALITY_UUID=11111111-2222-4333-8444-555555555555 ARGO_UUID=66666666-7777-4888-8999-aaaaaaaaaaaa \
    bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -eq 0 ]
  [ -s "$DATA_DIR/sing-box.json" ]
  [ ! -e "$DATA_DIR/xray.json" ]
  python3 -m json.tool "$DATA_DIR/sing-box.json" >/dev/null
  link="$(grep '^hysteria2://' "$DATA_DIR/links.txt")"
  pin="$(openssl x509 -in "$DATA_DIR/cert.pem" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
  [[ "$link" == *"insecure=1&pinSHA256=$pin"* ]]
  ! grep -Fq 'insecure=0' "$DATA_DIR/links.txt"
}

@test "custom HY2 certificate link retains normal TLS verification without a pin" {
  server_name=hy2.example.test
  mkdir -p "$DATA_DIR"
  openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TEST_TMP/ca.key" -out "$TEST_TMP/ca.pem" \
    -subj "/CN=HY2 Test CA" -days 2 >/dev/null 2>&1
  openssl req -newkey rsa:2048 -nodes -keyout "$DATA_DIR/key.pem" -out "$TEST_TMP/server.csr" \
    -subj "/CN=$server_name" >/dev/null 2>&1
  printf 'subjectAltName=DNS:%s\nextendedKeyUsage=serverAuth\n' "$server_name" > "$TEST_TMP/server.ext"
  openssl x509 -req -in "$TEST_TMP/server.csr" -CA "$TEST_TMP/ca.pem" -CAkey "$TEST_TMP/ca.key" \
    -CAcreateserial -out "$DATA_DIR/cert.pem" -days 2 -sha256 -extfile "$TEST_TMP/server.ext" >/dev/null 2>&1
  openssl verify -CAfile "$TEST_TMP/ca.pem" "$DATA_DIR/cert.pem" >/dev/null

  run env DATA_DIR="$DATA_DIR" BIN_DIR="$BIN_DIR" ARGOSBX_LIB_DIR="$ARGOSBX_LIB_DIR" \
    HY2_PORT=443 HY2_SNI="$server_name" REALITY_PORT=0 ARGO=0 SERVER_HOST=198.51.100.10 GENERATE_ONLY=1 \
    HY2_PASSWORD=hy2-test-password-123 HY2_OBFS_PASSWORD=obfs-test-password-123 \
    bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -eq 0 ]
  link="$(grep '^hysteria2://' "$DATA_DIR/links.txt")"
  [[ "$link" == *"insecure=0"* ]]
  [[ "$link" != *"pinSHA256="* ]]
}

@test "generate-only preserves fixed-tunnel and HTTPS-proxy Argo XHTTP links" {
  dec_key="mlkem768x25519plus.native.600s.serversecret"
  enc_key="mlkem768x25519plus.native.0rtt.clientpublic"
  token="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
  run env DATA_DIR="$DATA_DIR" BIN_DIR="$BIN_DIR" ARGOSBX_LIB_DIR="$ARGOSBX_LIB_DIR" \
    HY2_PORT=0 REALITY_PORT=0 ARGO=1 ARGO_TOKEN="$token" ARGO_DOMAIN=tunnel.example.com \
    ARGO_PUBLIC_DOMAIN=proxy.example.com ARGO_LISTEN=0.0.0.0 \
    ARGO_DEC_KEY="$dec_key" ARGO_ENC_KEY="$enc_key" GENERATE_ONLY=1 \
    bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -eq 0 ]
  [ ! -e "$DATA_DIR/sing-box.json" ]
  python3 -m json.tool "$DATA_DIR/xray.json" >/dev/null
  grep -Fq '"network": "xhttp"' "$DATA_DIR/xray.json"
  grep -Fq '@tunnel.example.com:443?' "$DATA_DIR/links.txt"
  grep -Fq '@proxy.example.com:443?' "$DATA_DIR/links.txt"
}

@test "default HY2 UDP and Reality TCP ports are both 8443" {
  key="$(printf 'A%.0s' {1..43})"
  run env DATA_DIR="$DATA_DIR" BIN_DIR="$BIN_DIR" ARGOSBX_LIB_DIR="$ARGOSBX_LIB_DIR" \
    SERVER_HOST=198.51.100.10 XRAY_DNS=localhost GENERATE_ONLY=1 \
    HY2_PASSWORD=hy2-test-password-123 HY2_OBFS_PASSWORD=obfs-test-password-123 \
    REALITY_PRIVATE_KEY="$key" REALITY_SID=abcdef12 \
    bash "$REPO_ROOT/entrypoint.sh"
  [ "$status" -eq 0 ]
  grep -q '"listen_port": 8443' "$DATA_DIR/sing-box.json"
  grep -q '"port": 8443' "$DATA_DIR/xray.json"
  grep -Fq '198.51.100.10:8443/?' "$DATA_DIR/links.txt"
  grep -Fq '198.51.100.10:8443?' "$DATA_DIR/links.txt"
  grep -Fq '8443:8443/udp' "$REPO_ROOT/docker-compose.yml"
  grep -Fq '8443:8443/tcp' "$REPO_ROOT/docker-compose.yml"
  grep -Fq 'EXPOSE 8443/tcp 8443/udp' "$REPO_ROOT/Dockerfile"
}

@test "STUN IPv4 mapped-address parsing returns the correct IP and port" {
  run perl -I"$REPO_ROOT/scripts" -MStunResponse=stun_parse -e '
    use strict;
    use warnings;
    sub response {
      my ($type, $ip, $port, $xor) = @_;
      my $address = unpack("N", pack("C4", split(/\./, $ip)));
      my $value = pack("CCnN", 0, 1, $port ^ ($xor ? 0x2112 : 0), $address ^ ($xor ? 0x2112A442 : 0));
      my $attribute = pack("nn", $type, length($value)) . $value;
      return pack("nnNa12", 0x0101, length($attribute), 0x2112A442, "abcdefghijkl") . $attribute;
    }
    for my $case ([0x0020, 1], [0x0001, 0]) {
      my ($type, $xor) = @$case;
      my $actual = stun_parse(response($type, "203.0.113.7", 45678, $xor));
      die "unexpected STUN mapping: " . (defined($actual) ? $actual : "undef")
        unless defined($actual) && $actual eq "203.0.113.7:45678";
    }
    my $valid = response(0x0020, "203.0.113.7", 45678, 1);
    my $wrong_type = $valid;
    substr($wrong_type, 0, 2) = pack("n", 0x0001);
    die "accepted a non-success response" if defined(stun_parse($wrong_type));
    my $bad_length = $valid;
    substr($bad_length, 2, 2) = pack("n", 0xffff);
    die "accepted a response with an invalid message length" if defined(stun_parse($bad_length));
    my $truncated = substr($valid, 0, length($valid) - 1);
    die "accepted a truncated response" if defined(stun_parse($truncated));
  '
  [ "$status" -eq 0 ]
}

@test "supervisor removes the temporary token file after a TERM shutdown" {
  token_file="$TEST_TMP/signal-token"
  printf '%s' 'abcdefgh1234' > "$token_file"
  bash -c 'sleep 30 & child=$!; exec env SUPERVISOR_CLEANUP_FILE="$1" perl "$2" "$child"' \
    _ "$token_file" "$REPO_ROOT/scripts/supervisor.pl" &
  supervisor=$!
  sleep 0.2
  kill -TERM "$supervisor"
  wait "$supervisor"
  [ ! -e "$token_file" ]
}

@test "supervisor terminates siblings and preserves an unexpected child exit code" {
  cat > "$TEST_TMP/sibling.sh" <<'SH'
#!/usr/bin/env bash
trap 'printf stopped > "$TERM_MARKER"; exit 0' TERM
while :; do sleep 0.05; done
SH
  cat > "$TEST_TMP/fail.sh" <<'SH'
#!/usr/bin/env bash
sleep 0.2
exit 7
SH
  chmod +x "$TEST_TMP/sibling.sh" "$TEST_TMP/fail.sh"
  run timeout 5 bash -c '
    TERM_MARKER="$1/sibling-term" "$1/sibling.sh" & sibling=$!
    "$1/fail.sh" & failing=$!
    exec env SUPERVISOR_CLEANUP_FILE="$1/token" perl "$2" "$sibling" "$failing"
  ' _ "$TEST_TMP" "$REPO_ROOT/scripts/supervisor.pl"
  [ "$status" -eq 7 ]
  [[ "$output" == *"proxy process exited unexpectedly (rc=7)"* ]]
  [ -f "$TEST_TMP/sibling-term" ]
  [ ! -e "$TEST_TMP/token" ]
}

@test "supervisor reaps multiple children that exit near-simultaneously" {
  cat > "$TEST_TMP/exit.sh" <<'SH'
#!/usr/bin/env bash
sleep 0.2
exit 4
SH
  chmod +x "$TEST_TMP/exit.sh"
  run timeout 5 bash -c '
    "$1/exit.sh" & first=$!
    "$1/exit.sh" & second=$!
    exec perl "$2" "$first" "$second"
  ' _ "$TEST_TMP" "$REPO_ROOT/scripts/supervisor.pl"
  [ "$status" -ne 0 ]
  [[ "$output" == *"proxy process exited unexpectedly"* ]]
}
