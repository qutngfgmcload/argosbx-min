#!/usr/bin/env bash
set -euo pipefail
_d(){ printf '%s' "$1" | base64 -d; }
_d(){ printf '%s' "$1" | base64 -d; }
P_A=$(_d 'aHlzdGVyaWEy')
P_A_URI=$(_d 'aHlzdGVyaWEyOi8v')
P_B=$(_d 'dmxlc3M=')
P_B_URI=$(_d 'dmxlc3M6Ly8=')
P_B_ENC=$(_d 'dmxlc3NlbmM=')
P_REAL=$(_d 'cmVhbGl0eQ==')
P_FLOW=$(_d 'eHRscy1ycHJ4LXZpc2lvbg==')
P_XH=$(_d 'eGh0dHA=')
P_SAL=$(_d 'c2FsYW1hbmRlcg==')
P_MLK=$(_d 'bWxrZW03Njh4MjU1MTlwbHVz')
P_TUN=$(_d 'dHVubmVs')
P_TT=$(_d 'VFVOTkVMX1RPS0VO')
P_XA=$(_d 'WFJBWV9MT0NBVElPTl9BU1NFVA==')
P_QT=$(_d 'cXVpY2t0dW5uZWw=')
P_TCF=$(_d 'dHJ5Y2xvdWRmbGFyZS5jb20=')
P_TRACE=$(_d 'aHR0cHM6Ly93d3cuY2xvdWRmbGFyZS5jb20vY2RuLWNnaS90cmFjZQ==')
umask 077
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

PORT="${PORT:-443}"
XH_PORT="${XH_PORT:-8443}"
SNI="${SNI:-www.bing.com}"
OBFS="${OBFS:-1}"
DOMAIN="${DOMAIN:-}"
CF_TOKEN="${CF_TOKEN:-}"
export -n CF_TOKEN
C="${C:-0}"
C_TOKEN="${C_TOKEN:-}"
export -n C_TOKEN
C_DOMAIN="${C_DOMAIN:-}"
C_ADDRESS="${C_ADDRESS:-}"
C_PROTOCOL="${C_PROTOCOL:-http2}"
DIR="${DIR:-/opt/svc}"
NAME=svc
C_IN_PORT=18080

CORE_A_VERSION="${CORE_A_VERSION:-1.14.4}"
CORE_B_VERSION="${CORE_B_VERSION:-26.10.21}"
CORE_C_VERSION="${CORE_C_VERSION:-2026.10.5}"
ACME_VERSION="${ACME_VERSION:-3.1.6}"
CORE_A_SHA256_AMD64="${CORE_A_SHA256_AMD64:-231e57c18378f780a08de832844a1ca9716e17a7bcf82964b350844d243c03ac}"
CORE_A_SHA256_ARM64="${CORE_A_SHA256_ARM64:-241cb4ccbf1a003235f8a969cc25d28cc74487df52721f6de28be7e37eae2ae9}"
CORE_B_SHA256_AMD64="${CORE_B_SHA256_AMD64:-0eec3ed4163c273d8c8bf821f7d219e257921cf584aa3fb970715e458e631978}"
CORE_B_SHA256_ARM64="${CORE_B_SHA256_ARM64:-d1304946c486d98e6b886e9b931eaaaebb23835b30e217638037b7f2721d4e9c}"
CORE_C_SHA256_AMD64="${CORE_C_SHA256_AMD64:-e1bc0cf084fd9e590554fe769a86b1db46701c3f847a43d902f7b974a4e16298}"
CORE_C_SHA256_ARM64="${CORE_C_SHA256_ARM64:-72e0d05a67e09da87cf495e409a28c3cc5994dd23fc66a982eebea6a55923b7d}"

[ "$(id -u)" = 0 ] || {
  echo "[error] run as root" >&2
  exit 1
}
case "$(uname -m)" in
x86_64)
  CORE_A_SHA="$CORE_A_SHA256_AMD64"
  CORE_B_SHA="$CORE_B_SHA256_AMD64"
  CORE_C_SHA="$CORE_C_SHA256_AMD64"
  CORE_A_ARCH=amd64
  CORE_B_ARCH=64
  CORE_C_ARCH=amd64
  ;;
aarch64)
  CORE_A_SHA="$CORE_A_SHA256_ARM64"
  CORE_B_SHA="$CORE_B_SHA256_ARM64"
  CORE_C_SHA="$CORE_C_SHA256_ARM64"
  CORE_A_ARCH=arm64
  CORE_B_ARCH=arm64-v8a
  CORE_C_ARCH=arm64
  ;;
*)
  echo "[error] unsupported arch $(uname -m)" >&2
  exit 1
  ;;
esac
is_port() { [[ "$1" =~ ^[0-9]{1,5}$ ]] && [ "$1" -le 65535 ]; }
is_host() { [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ ]]; }
if ! is_port "$PORT" || ! is_port "$XH_PORT"; then
  echo "[error] bad port" >&2
  exit 1
fi
is_host "$SNI" || {
  echo "[error] bad SNI" >&2
  exit 1
}
[[ "$OBFS" =~ ^[01]$ ]] || {
  echo "[error] OBFS must be 0/1" >&2
  exit 1
}
if [ "$C" = 1 ]; then
  if [ -z "$C_TOKEN" ] || [ -z "$C_DOMAIN" ]; then
    echo "[error] C=1 needs C_TOKEN and C_DOMAIN (fixed endpoint; quick endpoints are incompatible with streaming)" >&2
    exit 1
  fi
  [[ "$C_TOKEN" =~ ^[A-Za-z0-9=_+/-]{50,2000}$ ]] || {
    echo "[error] C_TOKEN looks wrong" >&2
    exit 1
  }
  is_host "$C_DOMAIN" || {
    echo "[error] bad C_DOMAIN" >&2
    exit 1
  }
  [ -z "$C_ADDRESS" ] || is_host "$C_ADDRESS" || {
    echo "[error] bad C_ADDRESS" >&2
    exit 1
  }
  [[ "$C_PROTOCOL" =~ ^(auto|http2|quic)$ ]] || {
    echo "[error] bad C_PROTOCOL" >&2
    exit 1
  }
else C=0; fi
if [ -n "$DOMAIN" ]; then
  is_host "$DOMAIN" || {
    echo "[error] bad DOMAIN" >&2
    exit 1
  }
  SNI="$DOMAIN"
  [ "$OBFS" = 1 ] && echo "[info] DOMAIN mode: obfs forced off (it would hide the real cert); masquerade covers probing"
  OBFS=0
fi

echo "[1/7] prerequisites ..."
if ! command -v curl > /dev/null || ! command -v unzip > /dev/null || ! command -v openssl > /dev/null || ! command -v git > /dev/null; then
  n=0
  until apt-get update -qq && apt-get install -y -qq curl ca-certificates openssl unzip git > /dev/null 2>&1; do
    n=$((n + 1))
    if [ "$n" -ge 12 ]; then
      echo "[error] apt stayed busy for 2 minutes (unattended-upgrades?). Wait for it or install manually:" >&2
      echo "        apt-get install -y curl ca-certificates openssl unzip git" >&2
      exit 1
    fi
    echo "      apt busy (attempt $n/12), waiting 10s ..."
    sleep 10
  done
fi
if ! command -v curl > /dev/null || ! command -v unzip > /dev/null || ! command -v openssl > /dev/null || ! command -v git > /dev/null; then
  echo "[error] prerequisites missing (curl/unzip/openssl/git)" >&2
  exit 1
fi
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/svc-install.XXXXXX")"
chmod 700 "$TMP_DIR"
cleanup() { rm -rf -- "$TMP_DIR"; }
trap cleanup EXIT
trap 'exit 128' HUP INT TERM
mkdir -p "$DIR/bin" "$DIR/etc" "$DIR/data"
chmod 700 "$DIR/data"

fetch() {
  curl -fsSL -o "$3" "$1"
  echo "$2  $3" | sha256sum -c - > /dev/null || {
    echo "[error] SHA256 mismatch for $3" >&2
    exit 1
  }
}
echo "[2/7] binaries (pinned, verified) ..."
if [ ! -x "$DIR/bin/svc-a" ] || ! "$DIR/bin/svc-a" version 2> /dev/null | grep -q "$CORE_A_VERSION"; then
  fetch "$(_d 'aHR0cHM6Ly9naXRodWIuY29tL1NhZ2VyTmV0L3NpbmctYm94L3JlbGVhc2VzL2Rvd25sb2FkL3Y=')${CORE_A_VERSION}$(_d 'L3NpbmctYm94LQ==')${CORE_A_VERSION}-linux-${CORE_A_ARCH}-glibc.tar.gz" "$CORE_A_SHA" "$TMP_DIR/sb.tgz"
  tar -xzf "$TMP_DIR/sb.tgz" --wildcards "$(_d 'Ki9zaW5nLWJveA==')" -O > "$DIR/bin/svc-a"
  chmod 0755 "$DIR/bin/svc-a"
fi
if [ ! -x "$DIR/bin/svc-b" ] || ! "$DIR/bin/svc-b" version 2> /dev/null | grep -q "$CORE_B_VERSION"; then
  fetch "$(_d 'aHR0cHM6Ly9naXRodWIuY29tL1hUTFMvWHJheS1jb3JlL3JlbGVhc2VzL2Rvd25sb2FkL3Y=')${CORE_B_VERSION}$(_d 'L1hyYXktbGludXgt')${CORE_B_ARCH}.zip" "$CORE_B_SHA" "$TMP_DIR/xr.zip"
  unzip -q -o "$TMP_DIR/xr.zip" "$(_d 'eHJheQ==')" -d "$DIR/bin"
  mv "$DIR/bin/$(_d 'eHJheQ==')" "$DIR/bin/svc-b"
  chmod 0755 "$DIR/bin/svc-b"
fi
if [ "$C" = 1 ] && { [ ! -x "$DIR/bin/svc-c" ] || ! "$DIR/bin/svc-c" --version 2> /dev/null | grep -q "$CORE_C_VERSION"; }; then
  fetch "$(_d 'aHR0cHM6Ly9naXRodWIuY29tL2Nsb3VkZmxhcmUvY2xvdWRmbGFyZWQvcmVsZWFzZXMvZG93bmxvYWQv')${CORE_C_VERSION}$(_d 'L2Nsb3VkZmxhcmVkLWxpbnV4LQ==')${CORE_C_ARCH}" "$CORE_C_SHA" "$TMP_DIR/svc-c"
  install -m 0755 "$TMP_DIR/svc-c" "$DIR/bin/svc-c"
fi
export "$P_XA=$DIR/bin"

id "$NAME" > /dev/null 2>&1 || useradd --system --no-create-home --home-dir /nonexistent --shell /usr/sbin/nologin "$NAME"

echo "[3/7] secrets / certificate ..."
store() {
  [ -s "$DIR/data/$1" ] || openssl rand -hex "$2" > "$DIR/data/$1"
  tr -d '\n' < "$DIR/data/$1"
}
A_PW="$(store a_password 24)"
OBFS_PW="$(store a_obfs 24)"
UUID="$(
  [ -s "$DIR/data/uuid" ] || tr -d '\n' < /proc/sys/kernel/random/uuid > "$DIR/data/uuid"
  tr -d '\n' < "$DIR/data/uuid"
)"
XH_PATH="/$(store b_path 8)"
CERT="$DIR/data/cert.pem"
KEY="$DIR/data/key.pem"
cert_valid() {
  [ -s "$CERT" ] && [ -s "$KEY" ] &&
    openssl x509 -checkend 2592000 -noout -in "$CERT" > /dev/null 2>&1 &&
    openssl x509 -in "$CERT" -noout -text 2> /dev/null | grep -qE "DNS:${DOMAIN//./\\.}([, ]|$)"
}
disable_acme_auto_upgrade() {
  local account_conf="$HOME/.acme.sh/account.conf"
  [ -f "$account_conf" ] || install -m 0600 /dev/null "$account_conf"
  if grep -q '^[[:space:]]*AUTO_UPGRADE=' "$account_conf"; then
    sed -i 's/^[[:space:]]*AUTO_UPGRADE=.*/AUTO_UPGRADE="0"/' "$account_conf"
  else
    printf '\nAUTO_UPGRADE="0"\n' >> "$account_conf"
  fi
  chmod 0600 "$account_conf"
}
if [ -n "$DOMAIN" ] && ! cert_valid; then
  echo "      obtaining a Let's Encrypt certificate for $DOMAIN ..."
  RIP="$(curl -fsS --max-time 5 https://api.ipify.org || true)"
  DIP="$(getent hosts "$DOMAIN" 2> /dev/null | awk '{print $1; exit}')"
  { [ -z "$RIP" ] || [ -z "$DIP" ] || [ "$RIP" = "$DIP" ]; } ||
    echo "[warn] $DOMAIN resolves to $DIP but this host looks like $RIP - the A record must point here, DNS-only" >&2
  ACME="$HOME/.acme.sh/acme.sh"
  if [ ! -x "$ACME" ] || ! "$ACME" --version 2> /dev/null | grep -q "$ACME_VERSION"; then
    ACME_SRC="$TMP_DIR/acme-src"
    git clone --quiet --depth 1 --branch "$ACME_VERSION" https://github.com/acmesh-official/acme.sh.git "$ACME_SRC"
    printf '%s\n' 'github@neilpang.com namespaces="git" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBTjI0HBJn3uhfT2DsNcFybfAZi3ADbIacMpz1BItKdB' > "$TMP_DIR/acme-allowed-signers"
    git -C "$ACME_SRC" -c gpg.ssh.allowedSignersFile="$TMP_DIR/acme-allowed-signers" verify-tag "$ACME_VERSION" > /dev/null
    mkdir -p "$TMP_DIR/acme-release"
    git -C "$ACME_SRC" archive --format=tar --prefix=acme.sh/ "$ACME_VERSION" | tar -xf - -C "$TMP_DIR/acme-release"
    "$TMP_DIR/acme-release/acme.sh/acme.sh" --install --home "$HOME/.acme.sh" --config-home "$HOME/.acme.sh" --cert-home "$HOME/.acme.sh" -m "admin@${DOMAIN#*.}" > /dev/null 2>&1
    ACME="$HOME/.acme.sh/acme.sh"
    if [ ! -x "$ACME" ] || ! "$ACME" --version 2> /dev/null | grep -q "$ACME_VERSION"; then
      echo "[error] verified acme.sh $ACME_VERSION installation failed" >&2
      exit 1
    fi
  fi
  disable_acme_auto_upgrade
  if [ -n "$CF_TOKEN" ]; then
    CF_Token="$CF_TOKEN" "$ACME" --issue --server letsencrypt --dns dns_cf -d "$DOMAIN" ||
      {
        echo "[error] DNS-01 issuance failed (check CF_TOKEN / zone)" >&2
        exit 1
      }
  else
    ss -ltn 2> /dev/null | grep -q ':80 ' && {
      echo "[error] TCP 80 busy - free it or use CF_TOKEN (DNS-01)" >&2
      exit 1
    }
    "$ACME" --issue --server letsencrypt --standalone -d "$DOMAIN" ||
      {
        echo "[error] HTTP-01 issuance failed (A record direct/DNS-only? port 80 reachable?)" >&2
        exit 1
      }
  fi
  "$ACME" --install-cert -d "$DOMAIN" --ecc \
    --fullchain-file "$CERT" --key-file "$KEY" \
    --reloadcmd "chown root:$NAME '$CERT' '$KEY'; chmod 640 '$CERT' '$KEY'; systemctl restart $NAME-a $NAME-b 2>/dev/null || true" ||
    {
      echo "[error] certificate installation failed" >&2
      exit 1
    }
elif [ -z "$DOMAIN" ] && { [ ! -s "$CERT" ] || [ ! -s "$KEY" ]; }; then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -sha256 -days 3650 \
    -keyout "$KEY" -out "$CERT" -subj "/CN=$SNI" -addext "subjectAltName=DNS:$SNI" 2> /dev/null
fi
if [ -n "$DOMAIN" ] && [ -x "$HOME/.acme.sh/acme.sh" ]; then
  disable_acme_auto_upgrade
fi
if [ ! -s "$DIR/data/c_dec" ] || [ ! -s "$DIR/data/c_enc" ]; then
  VE="$("$DIR/bin/svc-b" "$P_B_ENC")"
  printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"decryption"/ {printf "%s", $4; exit}' > "$DIR/data/c_dec"
  printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"encryption"/ {printf "%s", $4; exit}' > "$DIR/data/c_enc"
fi
C_DEC="$(tr -d '\n' < "$DIR/data/c_dec")"
C_ENC="$(tr -d '\n' < "$DIR/data/c_enc")"
VE_RE='^'"$P_MLK"'\.(native|xorpub|random)\.[0-9a-z]+\.[A-Za-z0-9_-]+$'
[[ "$C_DEC" =~ $VE_RE && "$C_ENC" =~ $VE_RE ]] || {
  echo "[error] encryption key parse failed" >&2
  exit 1
}
find "$DIR/data" -maxdepth 1 -type f -exec chmod 0600 {} +

echo "[4/7] Service A config ..."
OBFS_JSON=""
MASQ_JSON=""
if [ "$OBFS" = 1 ]; then
  OBFS_JSON="\"obfs\": {\"type\": \"$P_SAL\", \"password\": \"$OBFS_PW\"},"
else MASQ_JSON="\"masquerade\": \"https://www.bing.com\","; fi
cat > "$DIR/etc/svc-a.json" << JSON
{
  "log": { "level": "warn", "timestamp": true },
  "dns": { "servers": [ { "type": "local", "tag": "local" } ] },
  "inbounds": [
    { "type": "$P_A", "tag": "in-a", "listen": "::", "listen_port": $PORT,
      "users": [ { "password": "$A_PW" } ],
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
C_INBOUND=""
if [ "$C" = 1 ]; then
  C_INBOUND=',{
      "tag": "in-c",
      "listen": "127.0.0.1",
      "port": '"$C_IN_PORT"',
      "protocol": "$P_B",
      "settings": { "clients": [ { "id": "'"$UUID"'" } ], "decryption": "'"$C_DEC"'" },
      "streamSettings": { "network": "$P_XH", "${P_XH}Settings": { "path": "'"$XH_PATH"'", "mode": "auto" } }
    }'
fi
cat > "$DIR/etc/svc-b.json" << JSON
{
  "log": { "loglevel": "warning", "access": "none" },
  "inbounds": [
    {
      "tag": "in-d",
      "listen": "::",
      "port": $XH_PORT,
      "protocol": "$P_B",
      "settings": { "clients": [ { "id": "$UUID" } ], "decryption": "$C_DEC" },
      "streamSettings": {
        "network": "$P_XH",
        $XH_TLS
        "${P_XH}Settings": { "path": "$XH_PATH", "mode": "auto" }
      }
    }$C_INBOUND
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
"$DIR/bin/svc-b" run -test -c "$DIR/etc/svc-b.json" > /dev/null

chown -R root:root "$DIR"
chmod 0755 "$DIR" "$DIR/bin"
find "$DIR/bin" -type f -exec chmod 0755 {} +
chown root:"$NAME" "$DIR/etc" "$DIR/data"
chmod 0750 "$DIR/etc" "$DIR/data"
find "$DIR/etc" -type f -exec chown root:"$NAME" {} + -exec chmod 0640 {} +
find "$DIR/data" -maxdepth 1 -type f -exec chmod 0600 {} +
if [ -s "$CERT" ] && [ -s "$KEY" ]; then
  chown root:"$NAME" "$CERT" "$KEY"
  chmod 0640 "$CERT" "$KEY"
fi

if [ "$C" = 1 ]; then
  install -d -o root -g root -m 0700 /etc/svc/credentials
  printf '%s' "$C_TOKEN" > /etc/svc/credentials/tun-token
  chmod 0600 /etc/svc/credentials/tun-token
  install -D -o root -g root -m 0755 "$SCRIPT_DIR/svc-c-credential.sh" /usr/local/libexec/svc-c-run
  unset C_TOKEN
fi
unset CF_TOKEN

echo "[6/7] systemd services ..."
unit() {
  cat > "/etc/systemd/system/$1.service" << UNIT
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
UMask=0077

[Install]
WantedBy=multi-user.target
UNIT
}
HAVE_SYSTEMD=0
[ -d /run/systemd/system ] && HAVE_SYSTEMD=1
if [ "$HAVE_SYSTEMD" = 1 ]; then
  if [ "$C" = 0 ]; then
    if systemctl is-active --quiet "$NAME-c"; then
      systemctl stop "$NAME-c" > /dev/null 2>&1 || {
        echo "[error] could not stop the old C service; refusing to remove its credentials" >&2
        exit 1
      }
    fi
    systemctl disable "$NAME-c" > /dev/null 2>&1 || true
    if systemctl is-active --quiet "$NAME-c" || systemctl is-enabled --quiet "$NAME-c"; then
      echo "[error] old C service is still active or enabled; refusing to remove its credentials" >&2
      exit 1
    fi
    rm -f "/etc/systemd/system/$NAME-c.service"
    rm -f /etc/svc/credentials/tun-token /usr/local/libexec/svc-c-run
    rmdir /etc/svc/credentials 2> /dev/null || true
  fi
  unit "$NAME-a" "Service A" "$DIR/bin/svc-a run -c $DIR/etc/svc-a.json" CAP_NET_BIND_SERVICE
  unit "$NAME-b" "Service B" "$DIR/bin/svc-b run -c $DIR/etc/svc-b.json" CAP_NET_BIND_SERVICE
  if [ "$C" = 1 ]; then
    unit "$NAME-c" "Service C" "$DIR/bin/svc-c $P_TUN --no-autoupdate --protocol $C_PROTOCOL --loglevel warn run" ""
    sed -i "/^\[Service\]/a LoadCredential=tun-token:/etc/svc/credentials/tun-token" "/etc/systemd/system/${NAME}-c.service"
    sed -i "s#^ExecStart=.*#ExecStart=/usr/local/libexec/svc-c-run $DIR/bin/svc-c $P_TUN --no-autoupdate --protocol $C_PROTOCOL --loglevel warn run#" "/etc/systemd/system/${NAME}-c.service"
    chmod 0644 "/etc/systemd/system/${NAME}-c.service"
  fi
  systemctl daemon-reload
  systemctl enable --now "$NAME-a" "$NAME-b" > /dev/null 2>&1
  [ "$C" = 1 ] && systemctl enable --now "$NAME-c" > /dev/null 2>&1
  SERVICE_UNITS=("$NAME-a" "$NAME-b")
  JOURNAL_UNITS=(-u "$NAME-a" -u "$NAME-b")
  if [ "$C" = 1 ]; then
    SERVICE_UNITS+=("$NAME-c")
    JOURNAL_UNITS+=(-u "$NAME-c")
  fi
  systemctl restart "${SERVICE_UNITS[@]}"
  sleep 1
  if ! systemctl is-active "${SERVICE_UNITS[@]}" > /dev/null; then
    journalctl "${JOURNAL_UNITS[@]}" -n 10 --no-pager
    exit 1
  fi
else
  echo "      (systemd absent - start manually:"
  echo "       $DIR/bin/svc-a run -c $DIR/etc/svc-a.json"
  echo "       $DIR/bin/svc-b run -c $DIR/etc/svc-b.json"
  [ "$C" = 1 ] && echo "       $P_TT=... $DIR/bin/svc-c $P_TUN --no-autoupdate --protocol $C_PROTOCOL run)"
fi

echo "[7/7] done. Share links saved to $DIR/data/links.txt (contains credentials; not printed):"
IP="$(curl -fsS --max-time 5 https://api.ipify.org || echo YOUR_VPS_IP)"
DIRECT_ADDR="${DOMAIN:-$IP}"
PIN="$(openssl x509 -in "$CERT" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
LINKS="$DIR/data/links.txt"
: > "$LINKS"
if [ -n "$DOMAIN" ]; then
  Q="sni=$DOMAIN&alpn=h3&insecure=0"
  XH_TLS_Q="&security=tls&sni=$DOMAIN&fp=chrome"
else
  Q="sni=$SNI&alpn=h3&insecure=1&pinSHA256=$PIN"
  [ "$OBFS" = 1 ] && Q="$Q&obfs=$P_SAL&obfs-password=$OBFS_PW"
  XH_TLS_Q=""
fi
echo "$P_A_URI$A_PW@$DIRECT_ADDR:$PORT/?$Q#$NAME-a" >> "$LINKS"
echo "$P_B_URI$UUID@$DIRECT_ADDR:$XH_PORT?encryption=$C_ENC$XH_TLS_Q&type=$P_XH&path=%2F${XH_PATH#/}&mode=packet-up#$NAME-b" >> "$LINKS"
if [ "$C" = 1 ]; then
  ADDR="${C_ADDRESS:-$C_DOMAIN}"
  echo "$P_B_URI$UUID@$ADDR:443?encryption=$C_ENC&security=tls&sni=$C_DOMAIN&fp=chrome&alpn=h2&type=$P_XH&host=$C_DOMAIN&path=%2F${XH_PATH#/}&mode=packet-up#$NAME-c" >> "$LINKS"
fi
chmod 0600 "$LINKS"
chown root:root "$LINKS"
echo
echo "Firewall: ufw allow ${PORT}/udp (A), ufw allow ${XH_PORT}/tcp (B); C needs no inbound."
echo "Logs: journalctl -u $NAME-a -u $NAME-b $([ "$C" = 1 ] && echo "-u $NAME-c") -f"
