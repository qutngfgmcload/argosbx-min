#!/usr/bin/env bash
set -euo pipefail
_d(){ printf '%s' "$1" | base64 -d; }

PORT="${PORT:-443}"
XH_PORT="${XH_PORT:-8443}"
SNI="${SNI:-www.bing.com}"
OBFS="${OBFS:-1}"
DOMAIN="${DOMAIN:-}"
CF_TOKEN="${CF_TOKEN:-}"
ARGO="${ARGO:-0}"; ARG0_UNUSED=0
ARGO_TOKEN="${ARGO_TOKEN:-}"
ARGO_DOMAIN="${ARGO_DOMAIN:-}"
ARGO_ADDRESS="${ARGO_ADDRESS:-}"
ARGO_PROTOCOL="${ARGO_PROTOCOL:-http2}"
DIR="${DIR:-/opt/svc}"
NAME=svc
ARGO_IN_PORT=18080

CORE_A_VERSION="${CORE_A_VERSION:-1.14.4}"
CORE_B_VERSION="${CORE_B_VERSION:-26.10.21}"
CORE_C_VERSION="${CORE_C_VERSION:-2026.10.5}"
CORE_A_SHA256_AMD64="${CORE_A_SHA256_AMD64:-231e57c18378f780a08de832844a1ca9716e17a7bcf82964b350844d243c03ac}"
CORE_A_SHA256_ARM64="${CORE_A_SHA256_ARM64:-241cb4ccbf1a003235f8a969cc25d28cc74487df52721f6de28be7e37eae2ae9}"
CORE_B_SHA256_AMD64="${CORE_B_SHA256_AMD64:-0eec3ed4163c273d8c8bf821f7d219e257921cf584aa3fb970715e458e631978}"
CORE_B_SHA256_ARM64="${CORE_B_SHA256_ARM64:-d1304946c486d98e6b886e9b931eaaaebb23835b30e217638037b7f2721d4e9c}"
CORE_C_SHA256_AMD64="${CORE_C_SHA256_AMD64:-e1bc0cf084fd9e590554fe769a86b1db46701c3f847a43d902f7b974a4e16298}"
CORE_C_SHA256_ARM64="${CORE_C_SHA256_ARM64:-72e0d05a67e09da87cf495e409a28c3cc5994dd23fc66a982eebea6a55923b7d}"

[ "$(id -u)" = 0 ] || { echo "[error] run as root" >&2; exit 1; }
case "$(uname -m)" in
  x86_64)  CORE_A_SHA="$CORE_A_SHA256_AMD64"; CORE_B_SHA="$CORE_B_SHA256_AMD64"; CORE_C_SHA="$CORE_C_SHA256_AMD64"; CORE_A_ARCH=amd64; CORE_B_ARCH=64; CORE_C_ARCH=amd64 ;;
  aarch64) CORE_A_SHA="$CORE_A_SHA256_ARM64"; CORE_B_SHA="$CORE_B_SHA256_ARM64"; CORE_C_SHA="$CORE_C_SHA256_ARM64"; CORE_A_ARCH=arm64; CORE_B_ARCH=arm64-v8a; CORE_C_ARCH=arm64 ;;
  *) echo "[error] unsupported arch $(uname -m)" >&2; exit 1 ;;
esac
is_port() { [[ "$1" =~ ^[0-9]{1,5}$ ]] && [ "$1" -le 65535 ]; }
is_host() { [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ ]]; }
is_port "$PORT" && is_port "$XH_PORT" || { echo "[error] bad port" >&2; exit 1; }
is_host "$SNI" || { echo "[error] bad SNI" >&2; exit 1; }
[[ "$OBFS" =~ ^[01]$ ]] || { echo "[error] OBFS must be 0/1" >&2; exit 1; }
if [ "$ARGO" = 1 ]; then
  [ -n "$ARGO_TOKEN" ] && [ -n "$ARGO_DOMAIN" ] || { echo "[error] ARGO=1 needs ARGO_TOKEN and ARGO_DOMAIN (fixed tunnel; quick tunnels are incompatible with XHTTP)" >&2; exit 1; }
  [[ "$ARGO_TOKEN" =~ ^[A-Za-z0-9=_+/-]{50,2000}$ ]] || { echo "[error] ARGO_TOKEN looks wrong" >&2; exit 1; }
  is_host "$ARGO_DOMAIN" || { echo "[error] bad ARGO_DOMAIN" >&2; exit 1; }
  [ -z "$ARGO_ADDRESS" ] || is_host "$ARGO_ADDRESS" || { echo "[error] bad ARGO_ADDRESS" >&2; exit 1; }
  [[ "$ARGO_PROTOCOL" =~ ^(auto|http2|quic)$ ]] || { echo "[error] bad ARGO_PROTOCOL" >&2; exit 1; }
else ARGO=0; fi
if [ -n "$DOMAIN" ]; then
  is_host "$DOMAIN" || { echo "[error] bad DOMAIN" >&2; exit 1; }
  SNI="$DOMAIN"
  [ "$OBFS" = 1 ] && echo "[info] DOMAIN mode: obfs forced off (it would hide the real cert); masquerade covers probing"
  OBFS=0
fi

echo "[1/7] prerequisites ..."
if ! command -v curl >/dev/null || ! command -v unzip >/dev/null || ! command -v openssl >/dev/null; then
  n=0
  until apt-get update -qq && apt-get install -y -qq curl ca-certificates openssl unzip >/dev/null 2>&1; do
    n=$((n+1))
    if [ "$n" -ge 12 ]; then
      echo "[error] apt stayed busy for 2 minutes (unattended-upgrades?). Wait for it or install manually:" >&2
      echo "        apt-get install -y curl ca-certificates openssl unzip" >&2
      exit 1
    fi
    echo "      apt busy (attempt $n/12), waiting 10s ..."
    sleep 10
  done
fi
command -v curl >/dev/null && command -v unzip >/dev/null && command -v openssl >/dev/null \
  || { echo "[error] prerequisites missing (curl/unzip/openssl)" >&2; exit 1; }
mkdir -p "$DIR/bin" "$DIR/etc" "$DIR/data"; chmod 700 "$DIR/data"

fetch() {
  curl -fsSL -o "$3" "$1"
  echo "$2  $3" | sha256sum -c - >/dev/null || { echo "[error] SHA256 mismatch for $3" >&2; exit 1; }
}
echo "[2/7] binaries (pinned, verified) ..."
if [ ! -x "$DIR/bin/svc-a" ] || ! "$DIR/bin/svc-a" version 2>/dev/null | grep -q "$CORE_A_VERSION"; then
  fetch "$(_d 'aHR0cHM6Ly9naXRodWIuY29tL1NhZ2VyTmV0L3NpbmctYm94L3JlbGVhc2VzL2Rvd25sb2FkL3Y=')${CORE_A_VERSION}$(_d 'L3NpbmctYm94LQ==')${CORE_A_VERSION}-linux-${CORE_A_ARCH}-glibc.tar.gz" "$CORE_A_SHA" /tmp/sb.tgz
  tar -xzf /tmp/sb.tgz --wildcards "$(_d 'Ki9zaW5nLWJveA==')" -O > "$DIR/bin/svc-a"; chmod 0755 "$DIR/bin/svc-a"; rm -f /tmp/sb.tgz
fi
if [ ! -x "$DIR/bin/svc-b" ] || ! "$DIR/bin/svc-b" version 2>/dev/null | grep -q "$CORE_B_VERSION"; then
  fetch "$(_d 'aHR0cHM6Ly9naXRodWIuY29tL1hUTFMvWHJheS1jb3JlL3JlbGVhc2VzL2Rvd25sb2FkL3Y=')${CORE_B_VERSION}$(_d 'L1hyYXktbGludXgt')${CORE_B_ARCH}.zip" "$CORE_B_SHA" /tmp/xr.zip
  unzip -q -o /tmp/xr.zip "$(_d 'eHJheQ==')" -d "$DIR/bin"; mv "$DIR/bin/$(_d 'eHJheQ==')" "$DIR/bin/svc-b"; chmod 0755 "$DIR/bin/svc-b"; rm -f /tmp/xr.zip
fi
if [ "$ARGO" = 1 ] && { [ ! -x "$DIR/bin/svc-c" ] || ! "$DIR/bin/svc-c" --version 2>/dev/null | grep -q "$CORE_C_VERSION"; }; then
  fetch "$(_d 'aHR0cHM6Ly9naXRodWIuY29tL2Nsb3VkZmxhcmUvY2xvdWRmbGFyZWQvcmVsZWFzZXMvZG93bmxvYWQv')${CORE_C_VERSION}$(_d 'L2Nsb3VkZmxhcmVkLWxpbnV4LQ==')${CORE_C_ARCH}" "$CORE_C_SHA" "$DIR/bin/svc-c"
  chmod 0755 "$DIR/bin/svc-c"
fi
export XRAY_LOCATION_ASSET="$DIR/bin"

id "$NAME" >/dev/null 2>&1 || useradd --system --no-create-home --home-dir /nonexistent --shell /usr/sbin/nologin "$NAME"

echo "[3/7] secrets / certificate ..."
store() { [ -s "$DIR/data/$1" ] || openssl rand -hex "$2" > "$DIR/data/$1"; tr -d '\n' < "$DIR/data/$1"; }
HY2_PW="$(store hy2_password 24)"
OBFS_PW="$(store hy2_obfs 24)"
UUID="$( [ -s "$DIR/data/uuid" ] || tr -d '\n' < /proc/sys/kernel/random/uuid > "$DIR/data/uuid"; tr -d '\n' < "$DIR/data/uuid")"
XH_PATH="/$(store xh_path 8)"
CERT="$DIR/data/cert.pem"; KEY="$DIR/data/key.pem"
cert_valid() {
  [ -s "$CERT" ] && [ -s "$KEY" ] \
    && openssl x509 -checkend 2592000 -noout -in "$CERT" >/dev/null 2>&1 \
    && openssl x509 -in "$CERT" -noout -text 2>/dev/null | grep -qE "DNS:${DOMAIN//./\\.}([, ]|$)"
}
if [ -n "$DOMAIN" ] && ! cert_valid; then
  echo "      obtaining a Let's Encrypt certificate for $DOMAIN ..."
  RIP="$(curl -fsS --max-time 5 https://api.ipify.org || true)"
  DIP="$(getent hosts "$DOMAIN" 2>/dev/null | awk '{print $1; exit}')"
  { [ -z "$RIP" ] || [ -z "$DIP" ] || [ "$RIP" = "$DIP" ]; } || \
    echo "[warn] $DOMAIN resolves to $DIP but this host looks like $RIP - the A record must point here, DNS-only" >&2
  ACME="$HOME/.acme.sh/acme.sh"
  [ -x "$ACME" ] || curl -fsSL https://get.acme.sh | sh -s "admin@${DOMAIN#*.}" >/dev/null 2>&1
  [ -x "$ACME" ] || { echo "[error] acme.sh installation failed" >&2; exit 1; }
  if [ -n "$CF_TOKEN" ]; then
    CF_Token="$CF_TOKEN" "$ACME" --issue --server letsencrypt --dns dns_cf -d "$DOMAIN" \
      || { echo "[error] DNS-01 issuance failed (check CF_TOKEN / zone)" >&2; exit 1; }
  else
    ss -ltn 2>/dev/null | grep -q ':80 ' && { echo "[error] TCP 80 busy - free it or use CF_TOKEN (DNS-01)" >&2; exit 1; }
    "$ACME" --issue --server letsencrypt --standalone -d "$DOMAIN" \
      || { echo "[error] HTTP-01 issuance failed (A record direct/DNS-only? port 80 reachable?)" >&2; exit 1; }
  fi
  "$ACME" --install-cert -d "$DOMAIN" --ecc \
    --fullchain-file "$CERT" --key-file "$KEY" \
    --reloadcmd "chown $NAME: '$CERT' '$KEY'; chmod 600 '$KEY'; systemctl restart $NAME-a $NAME-b 2>/dev/null || true" \
    || { echo "[error] certificate installation failed" >&2; exit 1; }
elif [ -z "$DOMAIN" ] && { [ ! -s "$CERT" ] || [ ! -s "$KEY" ]; }; then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -sha256 -days 3650 \
    -keyout "$KEY" -out "$CERT" -subj "/CN=$SNI" -addext "subjectAltName=DNS:$SNI" 2>/dev/null
fi
if [ ! -s "$DIR/data/argo_dec" ] || [ ! -s "$DIR/data/argo_enc" ]; then
  VE="$("$DIR/bin/svc-b" vlessenc)"
  printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"decryption"/ {printf "%s", $4; exit}' > "$DIR/data/argo_dec"
  printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"encryption"/ {printf "%s", $4; exit}' > "$DIR/data/argo_enc"
fi
ARGO_DEC="$(tr -d '\n' < "$DIR/data/argo_dec")"; ARGO_ENC="$(tr -d '\n' < "$DIR/data/argo_enc")"
VE_RE='^mlkem768x25519plus\.(native|xorpub|random)\.[0-9a-z]+\.[A-Za-z0-9_-]+$'
[[ "$ARGO_DEC" =~ $VE_RE && "$ARGO_ENC" =~ $VE_RE ]] || { echo "[error] vlessenc key parse failed" >&2; exit 1; }
chmod 600 "$DIR/data"/*; chown -R "$NAME:" "$DIR"

echo "[4/7] Service A config ..."
OBFS_JSON=""; MASQ_JSON=""
if [ "$OBFS" = 1 ]; then OBFS_JSON="\"obfs\": {\"type\": \"salamander\", \"password\": \"$OBFS_PW\"},"
else MASQ_JSON="\"masquerade\": \"https://www.bing.com\","; fi
cat > "$DIR/etc/svc-a.json" <<JSON
{
  "log": { "level": "warn", "timestamp": true },
  "dns": { "servers": [ { "type": "local", "tag": "local" } ] },
  "inbounds": [
    { "type": "hysteria2", "tag": "in-a", "listen": "::", "listen_port": $PORT,
      "users": [ { "password": "$HY2_PW" } ],
      $OBFS_JSON
      $MASQ_JSON
      "tls": { "enabled": true, "server_name": "$SNI", "alpn": ["h3"], "min_version": "1.3",
        "certificate_path": "$CERT", "key_path": "$KEY" } }
  ],
  "outbounds": [ { "type": "direct", "tag": "direct", "domain_resolver": "local" } ],
  "route": { "rules": [
      { "action": "resolve", "server": "local" },
      { "ip_is_private": true, "action": "reject" },
      { "ip_cidr": ["100.64.0.0/10", "192.0.0.0/24", "198.18.0.0/15"], "action": "reject" } ],
    "final": "direct", "default_domain_resolver": "local" }
}
JSON
"$DIR/bin/svc-a" check -c "$DIR/etc/svc-a.json"

echo "[5/7] Service B config ..."
XH_TLS=""
if [ -n "$DOMAIN" ]; then
  XH_TLS='"security": "tls",
        "tlsSettings": { "certificates": [ { "certificateFile": "'"$CERT"'", "keyFile": "'"$KEY"'" } ], "alpn": ["h2", "http/1.1"] },'
fi
ARGO_INBOUND=""
if [ "$ARGO" = 1 ]; then
  ARGO_INBOUND=',{
      "tag": "in-c",
      "listen": "127.0.0.1",
      "port": '"$ARGO_IN_PORT"',
      "protocol": "vless",
      "settings": { "clients": [ { "id": "'"$UUID"'" } ], "decryption": "'"$ARGO_DEC"'" },
      "streamSettings": { "network": "xhttp", "xhttpSettings": { "path": "'"$XH_PATH"'", "mode": "auto" } }
    }'
fi
cat > "$DIR/etc/svc-b.json" <<JSON
{
  "log": { "loglevel": "warning", "access": "none" },
  "inbounds": [
    {
      "tag": "in-d",
      "listen": "::",
      "port": $XH_PORT,
      "protocol": "vless",
      "settings": { "clients": [ { "id": "$UUID" } ], "decryption": "$ARGO_DEC" },
      "streamSettings": {
        "network": "xhttp",
        $XH_TLS
        "xhttpSettings": { "path": "$XH_PATH", "mode": "auto" }
      }
    }$ARGO_INBOUND
  ],
  "outbounds": [
    { "tag": "direct", "protocol": "freedom",
      "settings": { "finalRules": [ { "action": "block",
        "ip": [ "0.0.0.0/8", "10.0.0.0/8", "100.64.0.0/10", "127.0.0.0/8", "169.254.0.0/16", "172.16.0.0/12", "192.0.0.0/24", "192.168.0.0/16", "198.18.0.0/15", "224.0.0.0/3", "::1/128", "fc00::/7", "fe80::/10" ] } ] },
      "streamSettings": { "sockopt": { "domainStrategy": "UseIP" } } }
  ],
  "routing": { "domainStrategy": "IPIfNonMatch", "rules": [] }
}
JSON
"$DIR/bin/svc-b" run -test -c "$DIR/etc/svc-b.json" >/dev/null

echo "[6/7] systemd services ..."
unit() {
  cat > "/etc/systemd/system/$1.service" <<UNIT
[Unit]
Description=$2 (svc)
After=network-online.target
Wants=network-online.target

[Service]
User=$NAME
ExecStart=$3
Restart=always
RestartSec=5
NoNewPrivileges=true
CapabilityBoundingSet=${4:-}
AmbientCapabilities=${4:-}
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
PrivateDevices=true
ProtectKernelTunables=true
ReadWritePaths=$DIR/data

[Install]
WantedBy=multi-user.target
UNIT
}
HAVE_SYSTEMD=0; [ -d /run/systemd/system ] && HAVE_SYSTEMD=1
if [ "$HAVE_SYSTEMD" = 1 ]; then
  unit "$NAME-a"  "Service A"        "$DIR/bin/svc-a run -c $DIR/etc/svc-a.json" CAP_NET_BIND_SERVICE
  unit "$NAME-b"   "Service B"      "$DIR/bin/svc-b run -c $DIR/etc/svc-b.json"        CAP_NET_BIND_SERVICE
  if [ "$ARGO" = 1 ]; then
    unit "$NAME-c" "Service C"    "$DIR/bin/svc-c tunnel --no-autoupdate --protocol $ARGO_PROTOCOL --loglevel warn run" ""
    sed -i "/^\[Service\]/a Environment=TUNNEL_TOKEN=$ARGO_TOKEN" "/etc/systemd/system/${NAME}-c.service"
    chmod 600 "/etc/systemd/system/${NAME}-c.service"
  fi
  systemctl daemon-reload
  systemctl enable --now "$NAME-a" "$NAME-b" >/dev/null 2>&1
  [ "$ARGO" = 1 ] && systemctl enable --now "$NAME-c" >/dev/null 2>&1
  systemctl restart "$NAME-a" "$NAME-b" $([ "$ARGO" = 1 ] && echo "$NAME-c")
  sleep 1
  systemctl is-active "$NAME-a" "$NAME-b" >/dev/null || { journalctl -u "$NAME-a" -n 10 --no-pager; journalctl -u "$NAME-b" -n 10 --no-pager; exit 1; }
else
  echo "      (systemd absent - start manually:"
  echo "       $DIR/bin/svc-a run -c $DIR/etc/svc-a.json"
  echo "       $DIR/bin/svc-b run -c $DIR/etc/svc-b.json"
  [ "$ARGO" = 1 ] && echo "       TUNNEL_TOKEN=... $DIR/bin/svc-c tunnel --no-autoupdate --protocol $ARGO_PROTOCOL run)"
fi

echo "[7/7] done. Share links (also saved to $DIR/data/links.txt):"
IP="$(curl -fsS --max-time 5 https://api.ipify.org || echo YOUR_VPS_IP)"
DIRECT_ADDR="${DOMAIN:-$IP}"
PIN="$(openssl x509 -in "$CERT" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
LINKS="$DIR/data/links.txt"; : > "$LINKS"
if [ -n "$DOMAIN" ]; then
  Q="sni=$DOMAIN&alpn=h3&insecure=0"
  XH_TLS_Q="&security=tls&sni=$DOMAIN&fp=chrome"
else
  Q="sni=$SNI&alpn=h3&insecure=0&pinSHA256=$PIN"; [ "$OBFS" = 1 ] && Q="$Q&obfs=salamander&obfs-password=$OBFS_PW"
  XH_TLS_Q=""
fi
echo "hysteria2://$HY2_PW@$DIRECT_ADDR:$PORT/?$Q#$NAME-a" | tee -a "$LINKS"
echo "vless://$UUID@$DIRECT_ADDR:$XH_PORT?encryption=$ARGO_ENC$XH_TLS_Q&type=xhttp&path=%2F${XH_PATH#/}&mode=packet-up#$NAME-b" | tee -a "$LINKS"
if [ "$ARGO" = 1 ]; then
  ADDR="${ARGO_ADDRESS:-$ARGO_DOMAIN}"
  echo "vless://$UUID@$ADDR:443?encryption=$ARGO_ENC&security=tls&sni=$ARGO_DOMAIN&fp=chrome&alpn=h2&type=xhttp&host=$ARGO_DOMAIN&path=%2F${XH_PATH#/}&mode=packet-up#$NAME-c" | tee -a "$LINKS"
fi
chmod 600 "$LINKS"; chown "$NAME:" "$LINKS"
echo
echo "Firewall: ufw allow ${PORT}/udp (A), ufw allow ${XH_PORT}/tcp (B); tunnel needs no inbound."
echo "Logs: journalctl -u $NAME-a -u $NAME-b $([ "$ARGO" = 1 ] && echo "-u $NAME-c") -f"
