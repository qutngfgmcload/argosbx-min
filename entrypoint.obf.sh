#!/usr/bin/env bash
set -euo pipefail
umask 077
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

DATA_DIR="${DATA_DIR:-/data}"
BIN_DIR="${BIN_DIR:-/opt/bin}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SVC_LIB_DIR="${SVC_LIB_DIR:-$SCRIPT_DIR/scripts}"
[ -d "$SVC_LIB_DIR" ] || SVC_LIB_DIR=/usr/local/lib/svc
NAT_SCRIPT="${NAT_SCRIPT:-$SVC_LIB_DIR/a-nat.pl}"
SIGNAL_REPORT_SCRIPT="${SIGNAL_REPORT_SCRIPT:-$SVC_LIB_DIR/signal-report.sh}"
SUPERVISOR_SCRIPT="${SUPERVISOR_SCRIPT:-$SVC_LIB_DIR/supervisor.obf.pl}"

A_PORT="${A_PORT:-8443}"
A_SNI="${A_SNI:-www.bing.com}"
A_OBFS="${A_OBFS:-1}"
MASQ_URL="${MASQ_URL:-https://www.bing.com}"
B_PORT="${B_PORT:-8443}"
B_SNI="${B_SNI:-addons.mozilla.org}"
C="${C:-0}"
C_PORT="${C_PORT:-18080}"
C_LISTEN="${C_LISTEN:-127.0.0.1}"
C_DOMAIN="${C_DOMAIN:-}"
C_PUBLIC_DOMAIN="${C_PUBLIC_DOMAIN:-}"
C_ADDRESS="${C_ADDRESS:-}"
C_PROTOCOL="${C_PROTOCOL:-auto}"
NODE_NAME="${NODE_NAME:-node}"
SERVER_HOST="${SERVER_HOST:-}"
METRICS_ADDR="127.0.0.1:20241"
A_NAT="${A_NAT:-0}"
SIGNAL_URL="${SIGNAL_URL:-}"
SIGNAL_TOKEN="${SIGNAL_TOKEN:-}"
export -n SIGNAL_TOKEN
SIGNAL_CA_BUNDLE="${SIGNAL_CA_BUNDLE:-}"
STUN_SERVERS="${STUN_SERVERS:-stun.l.google.com:19302}"
A_NAT_INTERNAL=18081
D="${D:-0}"
D_HOSTNAME="${D_HOSTNAME:-$NODE_NAME}"
D_LOGIN_SERVER="${D_LOGIN_SERVER:-}"
CTL_SOCK="/tmp/svc-e.sock"
CTL_KEY="${D_AUTHKEY:-}"
unset D_AUTHKEY

C_TOK="${C_TOKEN:-}"
unset C_TOKEN

die() {
  echo "[error] $*" >&2
  exit 1
}

is_port() { [[ "$1" =~ ^[0-9]{1,5}$ ]] && [ "$1" -le 65535 ]; }
is_host() { [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ ]]; }
is_port "$A_PORT" || die "A_PORT must be 0-65535"
is_port "$B_PORT" || die "B_PORT must be 0-65535"
if ! is_port "$C_PORT" || [ "$C_PORT" -lt 1024 ]; then die "C_PORT must be 1024-65535"; fi
is_host "$A_SNI" || die "invalid A_SNI"
is_host "$B_SNI" || die "invalid B_SNI"
[[ "$MASQ_URL" =~ ^https?://[A-Za-z0-9./:_-]+$ ]] || die "invalid MASQ_URL"
[[ "$NODE_NAME" =~ ^[A-Za-z0-9._-]{1,32}$ ]] || die "NODE_NAME: only A-Za-z0-9._- (max 32)"
[[ "$A_OBFS" =~ ^[01]$ ]] || die "A_OBFS must be 0 or 1"
[[ "$C" =~ ^[01]$ ]] || die "C must be 0 or 1"
[[ "$C_PROTOCOL" =~ ^(auto|http2|quic)$ ]] || die "C_PROTOCOL must be auto, http2 or quic"
[[ "${C_EDGE_IP:-auto}" =~ ^(auto|4|6)$ ]] || die "C_EDGE_IP must be auto, 4 or 6"
[ -z "${CORE_DNS:-}" ] || [[ "$CORE_DNS" =~ ^(localhost|https?://[A-Za-z0-9._:/-]+)$ ]] || die "CORE_DNS must be 'localhost' or an http(s) URL"
[[ "$A_NAT" =~ ^[01]$ ]] || die "A_NAT must be 0 or 1"
[ "$A_NAT" = 0 ] || [ "$A_PORT" != 0 ] || die "A_NAT=1 requires A_PORT != 0"
[ "$A_PORT" != "$A_NAT_INTERNAL" ] || die "A_PORT conflicts with the internal NAT port $A_NAT_INTERNAL"
[ -z "$SIGNAL_URL" ] || [[ "$SIGNAL_URL" =~ ^https://[A-Za-z0-9._:-]+(/[A-Za-z0-9._/-]*)?$ ]] || die "invalid SIGNAL_URL (HTTPS required)"
[ -z "$SIGNAL_TOKEN" ] || [[ "$SIGNAL_TOKEN" =~ ^[A-Za-z0-9._:=+-]{8,256}$ ]] || die "invalid SIGNAL_TOKEN"
[ -n "$SIGNAL_TOKEN" ] && [ -z "$SIGNAL_URL" ] && die "SIGNAL_TOKEN requires SIGNAL_URL"
[ -z "$SIGNAL_CA_BUNDLE" ] || [ -r "$SIGNAL_CA_BUNDLE" ] || die "SIGNAL_CA_BUNDLE is not readable"
[[ "$STUN_SERVERS" =~ ^[A-Za-z0-9.,:-]+$ ]] || die "invalid STUN_SERVERS"
[[ "$D" =~ ^[01]$ ]] || die "D must be 0 or 1"
if [ "$D" = 1 ]; then
  [ "$A_PORT" != 0 ] || die "D=1 requires A_PORT != 0 (it exposes Service A)"
  [ "$A_NAT" = 0 ] || die "D=1 and A_NAT=1 are mutually exclusive"
fi
[ -z "$D_LOGIN_SERVER" ] || [[ "$D_LOGIN_SERVER" =~ ^https?://[A-Za-z0-9._:-]+/?$ ]] || die "invalid D_LOGIN_SERVER"
[[ "$D_HOSTNAME" =~ ^[A-Za-z0-9-]{1,63}$ ]] || die "invalid D_HOSTNAME (A-Za-z0-9- only; NODE_NAME default must comply)"
[ -z "$C_DOMAIN" ] || is_host "$C_DOMAIN" || die "invalid C_DOMAIN"
[ -z "$C_ADDRESS" ] || is_host "$C_ADDRESS" || die "invalid C_ADDRESS"
[[ "$C_LISTEN" =~ ^(127\.0\.0\.1|0\.0\.0\.0)$ ]] || die "C_LISTEN must be 127.0.0.1 or 0.0.0.0"
[ -z "$C_PUBLIC_DOMAIN" ] || is_host "$C_PUBLIC_DOMAIN" || die "invalid C_PUBLIC_DOMAIN"
[ -z "$C_TOK" ] || [[ "$C_TOK" =~ ^[A-Za-z0-9=_+/-]{50,2000}$ ]] || die "C_TOKEN has an unexpected format"
[ -z "$C_TOK" ] || [ -n "$C_DOMAIN" ] || die "C_DOMAIN is required together with C_TOKEN (fixed endpoint)"
[ -z "$C_TOK" ] || [ "$C" = 1 ] || die "C_TOKEN is set but C=0"
[ -z "$C_DOMAIN" ] || [ -n "$C_TOK" ] || die "C_DOMAIN is only used with C_TOKEN; leave it empty for a quick endpoint"
FIXED_C=0
if [ -n "$C_TOK" ]; then FIXED_C=1; fi
if [ "$A_PORT" = 0 ] && [ "$B_PORT" = 0 ] && [ "$C" = 0 ]; then die "all protocols disabled"; fi
for v in A_PASSWORD A_OBFS_PASSWORD B_UUID C_UUID; do
  [ -z "${!v:-}" ] || [[ "${!v}" =~ ^[A-Za-z0-9-]{16,64}$ ]] || die "$v: 16-64 chars of A-Za-z0-9-"
done
[ -z "${B_PRIVATE_KEY:-}" ] || [[ "${B_PRIVATE_KEY}" =~ ^[A-Za-z0-9_-]{40,48}$ ]] || die "invalid B_PRIVATE_KEY (x25519 base64url)"
[ -z "${B_SID:-}" ] || [[ "${B_SID}" =~ ^[0-9a-f]{2,16}$ ]] || die "invalid B_SID (even-length hex, max 16)"
[ -z "${C_PATH:-}" ] || [[ "${C_PATH}" =~ ^[0-9a-f]{4,32}$ ]] || die "invalid C_PATH (hex, no leading slash)"
VE_KEY_RE='^'"$P_MLK"'\.(native|xorpub|random)\.[0-9a-z]+\.[A-Za-z0-9_-]+$'
[ -z "${C_DEC_KEY:-}" ] || [[ "${C_DEC_KEY}" =~ $VE_KEY_RE ]] || die "invalid C_DEC_KEY (server value)"
[ -z "${C_ENC_KEY:-}" ] || [[ "${C_ENC_KEY}" =~ $VE_KEY_RE ]] || die "invalid C_ENC_KEY (client value)"
if [ -n "${C_DEC_KEY:-}" ] || [ -n "${C_ENC_KEY:-}" ]; then
  { [ -n "${C_DEC_KEY:-}" ] && [ -n "${C_ENC_KEY:-}" ]; } || die "C_DEC_KEY and C_ENC_KEY must be set together"
  [[ "$C_DEC_KEY" == *".600s."* ]] || die "C_DEC_KEY must be the decryption (.600s.) value"
  [[ "$C_ENC_KEY" == *".0rtt."* ]] || die "C_ENC_KEY must be the encryption (.0rtt.) value"
fi
[ -z "${B_DEC_KEY:-}" ] || [[ "${B_DEC_KEY}" =~ $VE_KEY_RE ]] || die "invalid B_DEC_KEY (server value)"
[ -z "${B_ENC_KEY:-}" ] || [[ "${B_ENC_KEY}" =~ $VE_KEY_RE ]] || die "invalid B_ENC_KEY (client value)"
if [ -n "${B_DEC_KEY:-}" ] || [ -n "${B_ENC_KEY:-}" ]; then
  { [ -n "${B_DEC_KEY:-}" ] && [ -n "${B_ENC_KEY:-}" ]; } || die "B_DEC_KEY and B_ENC_KEY must be set together"
  [[ "$B_DEC_KEY" == *".600s."* ]] || die "B_DEC_KEY must be the decryption (.600s.) value"
  [[ "$B_ENC_KEY" == *".0rtt."* ]] || die "B_ENC_KEY must be the encryption (.0rtt.) value"
fi

SIGNAL_TOKEN_FILE=""
cleanup_signal_token() { [ -z "$SIGNAL_TOKEN_FILE" ] || rm -f -- "$SIGNAL_TOKEN_FILE"; }
trap cleanup_signal_token EXIT
if [ -n "$SIGNAL_TOKEN" ]; then
  SIGNAL_TOKEN_FILE="$(mktemp "${TMPDIR:-/tmp}/svc-signal-token.XXXXXX")"
  chmod 600 "$SIGNAL_TOKEN_FILE"
  printf '%s' "$SIGNAL_TOKEN" > "$SIGNAL_TOKEN_FILE"
fi
unset SIGNAL_TOKEN

ORIG_DATA_DIR="$DATA_DIR"
mkdir -p "$DATA_DIR/secrets" 2> /dev/null || true
chmod 700 "$DATA_DIR" "$DATA_DIR/secrets" 2> /dev/null || true
if ! (: > "$DATA_DIR/secrets/.writable") 2> /dev/null; then
  DATA_DIR="${TMPDIR:-/tmp}/svc-data"
  echo "[warn] $ORIG_DATA_DIR is not writable by uid $(id -u) (PaaS volume permissions?); falling back to $DATA_DIR" >&2
  echo "[warn] secrets and links will NOT survive restarts in fallback mode - fix the volume ownership or remount" >&2
  mkdir -p "$DATA_DIR/secrets"
  chmod 700 "$DATA_DIR" "$DATA_DIR/secrets"
  : > "$DATA_DIR/secrets/.writable"
fi
rm -f "$DATA_DIR/secrets/.writable"

secret() {
  local f="$DATA_DIR/secrets/$1"
  if [ -n "${3:-}" ]; then
    printf '%s' "$3"
    return
  fi
  [ -s "$f" ] || openssl rand -hex "$2" | tr -d '\n' > "$f"
  tr -d '\n' < "$f"
}
uuid_secret() {
  local f="$DATA_DIR/secrets/$1"
  if [ -n "${2:-}" ]; then
    printf '%s' "$2"
    return
  fi
  [ -s "$f" ] || tr -d '\n' < /proc/sys/kernel/random/uuid > "$f"
  tr -d '\n' < "$f"
}
A_PW="$(secret a_password 24 "${A_PASSWORD:-}")"
OBFS_PW="$(secret a_obfs 24 "${A_OBFS_PASSWORD:-}")"
UUID="$(uuid_secret uuid "${B_UUID:-}")"
C_ID="$(uuid_secret c_uuid "${C_UUID:-}")"
unset A_PASSWORD A_OBFS_PASSWORD B_UUID C_UUID

if [ "$A_PORT" != 0 ] || [ "$B_PORT" != 0 ]; then
  if [ -z "$SERVER_HOST" ]; then
    for u in https://api.ipify.org https://icanhazip.com; do
      ip="$(curl -fsS --max-time 5 "$u" 2> /dev/null | tr -d '[:space:]' || true)"
      if [[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ || "$ip" =~ ^[0-9a-fA-F:]+:[0-9a-fA-F:]+$ ]]; then
        SERVER_HOST="$ip"
        break
      fi
    done
    [ -n "$SERVER_HOST" ] || {
      echo "[warn] cannot detect public IP; set SERVER_HOST" >&2
      SERVER_HOST="YOUR_SERVER_IP"
    }
  fi
  [[ "$SERVER_HOST" =~ ^[A-Za-z0-9.:-]+$ ]] || die "invalid SERVER_HOST"
fi
URL_HOST="$SERVER_HOST"
[[ "$SERVER_HOST" == *:* ]] && URL_HOST="[$SERVER_HOST]"

LINKS="$DATA_DIR/links.txt"
: > "$LINKS"
PIDS=()
export "$P_XA=${!P_XA:-$BIN_DIR}"

if [ "$A_PORT" != 0 ]; then
  CERT="$DATA_DIR/cert.pem"
  KEY="$DATA_DIR/key.pem"
  MARK="$DATA_DIR/cert.selfsigned"
  if [ -s "$CERT" ] && [ -s "$KEY" ] && [ ! -f "$MARK" ]; then
    CERT_MODE=custom
  else
    CERT_MODE=selfsigned
    if [ ! -s "$CERT" ] || [ ! -s "$KEY" ] || [ "$(cat "$MARK" 2> /dev/null)" != "$A_SNI" ]; then
      rm -f "$CERT" "$KEY"
      openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -sha256 -days 3650 \
        -keyout "$KEY" -out "$CERT" -subj "/CN=$A_SNI" -addext "subjectAltName=DNS:$A_SNI" 2> /dev/null
      printf '%s' "$A_SNI" > "$MARK"
    fi
  fi

  OBFS_JSON=""
  MASQ_JSON=""
  if [ "$A_OBFS" = 1 ]; then
    OBFS_JSON="\"obfs\": {\"type\": \"$P_SAL\", \"password\": \"$OBFS_PW\"},"
  else MASQ_JSON="\"masquerade\": \"$MASQ_URL\","; fi

  A_LISTEN="::"
  A_PORTN=$A_PORT
  if [ "$A_NAT" = 1 ]; then
    A_LISTEN="127.0.0.1"
    A_PORTN=$A_NAT_INTERNAL
  fi

  cat > "$DATA_DIR/svc-a.json" << JSON
{
  "log": { "level": "warn", "timestamp": true },
  "dns": { "servers": [ { "type": "local", "tag": "local" } ] },
  "inbounds": [
    {
      "type": "$P_A",
      "tag": "in-a",
      "listen": "$A_LISTEN",
      "listen_port": $A_PORTN,
      "users": [ { "password": "$A_PW" } ],
      $OBFS_JSON
      $MASQ_JSON
      "tls": {
        "enabled": true,
        "server_name": "$A_SNI",
        "alpn": ["h3"],
        "min_version": "1.3",
        "certificate_path": "$CERT",
        "key_path": "$KEY"
      }
    }
  ],
  "outbounds": [ { "type": "direct", "tag": "direct", "domain_resolver": "local" } ],
  "route": {
    "rules": [
      { "action": "resolve", "server": "local" },
      { "ip_is_private": true, "action": "reject" },
      { "ip_cidr": ["100.64.0.0/10", "192.0.0.0/24", "198.18.0.0/15"], "action": "reject" }
    ],
    "final": "direct",
    "default_domain_resolver": "local"
  }
}
JSON
  "$BIN_DIR/svc-a" check -c "$DATA_DIR/svc-a.json"

  Q="sni=$A_SNI&alpn=h3"
  if [ "$CERT_MODE" = selfsigned ]; then
    PIN="$(openssl x509 -in "$CERT" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
    Q="$Q&insecure=1&pinSHA256=$PIN"
  else
    Q="$Q&insecure=0"
  fi
  [ "$A_OBFS" = 1 ] && Q="$Q&obfs=$P_SAL&obfs-password=$OBFS_PW"

  if [ "$A_NAT" = 1 ]; then
    :
  elif [ "$D" = 1 ]; then
    :
  else
    echo "$P_A_URI$A_PW@$URL_HOST:$A_PORT/?$Q#$NODE_NAME-a" >> "$LINKS"
  fi
fi

CORE_INBOUNDS=""
if [ "$B_PORT" != 0 ]; then
  if [ -n "${B_DEC_KEY:-}" ] && [ -n "${B_ENC_KEY:-}" ]; then
    B_DEC="$B_DEC_KEY"
    B_ENC="$B_ENC_KEY"
  else
    if [ ! -s "$DATA_DIR/secrets/b_dec" ] || [ ! -s "$DATA_DIR/secrets/b_enc" ]; then
      VE="$("$BIN_DIR/svc-b" "$P_B_ENC")"
      printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"decryption"/ {printf "%s", $4; exit}' > "$DATA_DIR/secrets/b_dec"
      printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"encryption"/ {printf "%s", $4; exit}' > "$DATA_DIR/secrets/b_enc"
    fi
    B_DEC="$(tr -d '\n' < "$DATA_DIR/secrets/b_dec")"
    B_ENC="$(tr -d '\n' < "$DATA_DIR/secrets/b_enc")"
  fi
  RE='^mlkem768x25519plus\.(native|xorpub|random)\.[0-9a-z]+\.[A-Za-z0-9_-]+$'
  [[ "$B_DEC" =~ $RE && "$B_ENC" =~ $RE ]] || die "could not read encryption keys (delete $DATA_DIR/secrets/b_dec and b_enc to regenerate)"
  [[ "$B_DEC" == *".600s."* && "$B_ENC" == *".0rtt."* ]] || die "invalid encryption key pair"
  unset B_DEC_KEY B_ENC_KEY VE
  if [ -n "${B_PRIVATE_KEY:-}" ]; then
    R_PRIV="$B_PRIVATE_KEY"
  else
    PRIV_FILE="$DATA_DIR/secrets/b_private"
    if [ ! -s "$PRIV_FILE" ]; then
      "$BIN_DIR/svc-b" x25519 | awk -F': *' 'tolower($0) ~ /^private/ {printf "%s",$2}' > "$PRIV_FILE"
    fi
    R_PRIV="$(tr -d '\n' < "$PRIV_FILE")"
  fi
  unset B_PRIVATE_KEY
  R_PUB="$("$BIN_DIR/svc-b" x25519 -i "$R_PRIV" | awk -F': *' 'tolower($1) ~ /^(password|public)/ {printf "%s",$2; exit}')"
  if [ -z "$R_PRIV" ] || [ -z "$R_PUB" ]; then die "failed to derive keys"; fi
  SID="$(secret b_sid 8 "${B_SID:-}")"
  unset B_SID
  CORE_INBOUNDS="$(
    cat << JSON
    {
      "tag": "in-b",
      "listen": "::",
      "port": $B_PORT,
      "protocol": "$P_B",
      "settings": { "clients": [ { "id": "$UUID", "flow": "$P_FLOW" } ], "decryption": "$B_DEC" },
      "streamSettings": {
        "network": "tcp",
        "security": "$P_REAL",
        "${P_REAL}Settings": {
          "show": false,
          "target": "$B_SNI:443",
          "xver": 0,
          "serverNames": [ "$B_SNI" ],
          "privateKey": "$R_PRIV",
          "shortIds": [ "$SID" ]
        }
      }
    }
JSON
  )"
  echo "$P_B_URI$UUID@$URL_HOST:$B_PORT?encryption=$B_ENC&flow=$P_FLOW&security=$P_REAL&sni=$B_SNI&fp=chrome&pbk=$R_PUB&sid=$SID&type=tcp&headerType=none#$NODE_NAME-b" >> "$LINKS"
fi

if [ "$C" = 1 ]; then
  XH_PATH="/$(secret c_path 8 "${C_PATH:-}")"
  unset C_PATH
  if [ -n "${C_DEC_KEY:-}" ] && [ -n "${C_ENC_KEY:-}" ]; then
    C_DEC="$C_DEC_KEY"
    C_ENC="$C_ENC_KEY"
  else
    if [ ! -s "$DATA_DIR/secrets/c_dec" ] || [ ! -s "$DATA_DIR/secrets/c_enc" ]; then
      VE="$("$BIN_DIR/svc-b" "$P_B_ENC")"
      printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"decryption"/ {printf "%s", $4; exit}' > "$DATA_DIR/secrets/c_dec"
      printf '%s\n' "$VE" | awk -F'"' '/^Authentication:/ {on = ($0 ~ /X25519/)} on && /"encryption"/ {printf "%s", $4; exit}' > "$DATA_DIR/secrets/c_enc"
    fi
    C_DEC="$(tr -d '\n' < "$DATA_DIR/secrets/c_dec")"
    C_ENC="$(tr -d '\n' < "$DATA_DIR/secrets/c_enc")"
    RE='^mlkem768x25519plus\.(native|xorpub|random)\.[0-9a-z]+\.[A-Za-z0-9_-]+$'
    [[ "$C_DEC" =~ $RE && "$C_ENC" =~ $RE ]] || die "could not read encryption keys (delete $DATA_DIR/secrets/c_dec and c_enc to regenerate)"
  fi
  unset C_DEC_KEY C_ENC_KEY
  C_IN="$(
    cat << JSON
    {
      "tag": "in-c",
      "listen": "$C_LISTEN",
      "port": $C_PORT,
      "protocol": "$P_B",
      "settings": { "clients": [ { "id": "$C_ID" } ], "decryption": "$C_DEC" },
      "streamSettings": { "network": "$P_XH", "${P_XH}Settings": { "path": "$XH_PATH", "mode": "auto" } }
    }
JSON
  )"
  CORE_INBOUNDS="${CORE_INBOUNDS:+$CORE_INBOUNDS,
}$C_IN"
fi

if [ -n "$CORE_INBOUNDS" ]; then
  DNS_VAL="${CORE_DNS:-}"
  if [ -z "$DNS_VAL" ]; then
    if curl -4 -fsS -o /dev/null --connect-timeout 3 --max-time 5 $P_TRACE 2> /dev/null; then
      DNS_VAL="https://1.1.1.1/dns-query"
      echo "[info] core DNS via DoH (1.1.1.1)" >&2
    else
      DNS_VAL="localhost"
    fi
  fi
  cat > "$DATA_DIR/svc-b.json" << JSON
{
  "log": { "loglevel": "warning", "access": "none" },
  "dns": { "servers": [ "$DNS_VAL" ], "queryStrategy": "UseIPv4" },
  "inbounds": [
$CORE_INBOUNDS
  ],
  "outbounds": [
    {
      "tag": "direct",
      "protocol": "freedom",
      "settings": {
        "finalRules": [
          { "action": "block", "ip": [ "0.0.0.0/8", "10.0.0.0/8", "100.64.0.0/10", "127.0.0.0/8", "169.254.0.0/16", "172.16.0.0/12", "192.0.0.0/24", "192.168.0.0/16", "198.18.0.0/15", "224.0.0.0/3", "::1/128", "fc00::/7", "fe80::/10" ] }
        ]
      },
      "streamSettings": { "sockopt": { "domainStrategy": "UseIP" } }
    }
  ],
  "routing": { "domainStrategy": "IPIfNonMatch", "rules": [] }
}
JSON
  "$BIN_DIR/svc-b" run -test -c "$DATA_DIR/svc-b.json" > /dev/null
fi

c_link() {
  local d="$1" addr
  addr="${C_ADDRESS:-$d}"
  echo "$P_B_URI$C_ID@$addr:443?encryption=$C_ENC&security=tls&sni=$d&fp=chrome&alpn=h2&type=$P_XH&host=$d&path=%2F${XH_PATH#/}&mode=packet-up#$NODE_NAME-c" >> "$LINKS"
}
[ "$C" = 1 ] && [ -n "$C_TOK" ] && c_link "$C_DOMAIN"

if [ "$C" = 1 ] && [ -n "$C_PUBLIC_DOMAIN" ]; then
  echo "$P_B_URI$C_ID@$C_PUBLIC_DOMAIN:443?encryption=$C_ENC&security=tls&sni=$C_PUBLIC_DOMAIN&fp=chrome&alpn=h2&type=$P_XH&host=$C_PUBLIC_DOMAIN&path=%2F${XH_PATH#/}&mode=packet-up#$NODE_NAME-direct" >> "$LINKS"
fi

echo "[ok] configs generated. Share links (contain secrets, NOT printed to logs):"
echo "     docker exec <container> cat $LINKS"
[ "${GENERATE_ONLY:-0}" = 1 ] && exit 0

RUN_C=1
if [ "$C" = 1 ] && [ -z "$C_TOK" ] && [ -n "$C_PUBLIC_DOMAIN" ]; then
  RUN_C=0
  echo "[info] C_PUBLIC_DOMAIN set without C_TOKEN: skipping the edge connection, serving the direct endpoint only"
fi
if [ "$A_PORT" != 0 ]; then
  "$BIN_DIR/svc-a" run -c "$DATA_DIR/svc-a.json" &
  PIDS+=($!)
fi
if [ "$A_PORT" != 0 ] && [ "$A_NAT" = 1 ]; then
  NAT_PORT="$A_PORT" NAT_UP_PORT="$A_NAT_INTERNAL" NAT_STUN="$STUN_SERVERS" \
    NAT_LINKS="$LINKS" NAT_URI="$P_A_URI$A_PW@%s/?$Q#$NODE_NAME-a" \
    NAT_REPORT="$SIGNAL_URL" NAT_TOKEN_FILE="$SIGNAL_TOKEN_FILE" NAT_CA_BUNDLE="$SIGNAL_CA_BUNDLE" \
    NAT_REPORT_SCRIPT="$SIGNAL_REPORT_SCRIPT" \
    perl "$NAT_SCRIPT" &
  PIDS+=($!)
fi
if [ -n "$CORE_INBOUNDS" ]; then
  "$BIN_DIR/svc-b" run -c "$DATA_DIR/svc-b.json" &
  PIDS+=($!)
fi
if [ "$C" = 1 ] && [ "$RUN_C" = 1 ]; then
  EDGE_IP="${C_EDGE_IP:-}"
  if [ -z "$EDGE_IP" ]; then
    if curl -6 -fsS -o /dev/null --connect-timeout 3 --max-time 5 $P_TRACE 2> /dev/null; then
      EDGE_IP=auto
    else
      EDGE_IP=4
      echo "[info] IPv6 egress unusable: forcing edge IP version 4" >&2
    fi
  fi
  TUN_ARGS=("$P_TUN" --no-autoupdate --protocol "$C_PROTOCOL" --edge-ip-version "$EDGE_IP" --metrics "$METRICS_ADDR" --loglevel warn)
  if [ -n "$C_TOK" ]; then
    env "$P_TT=$C_TOK" "$BIN_DIR/svc-c" "${TUN_ARGS[@]}" run &
    TUN_PID=$!
  else
    "$BIN_DIR/svc-c" "${TUN_ARGS[@]}" --url "http://127.0.0.1:$C_PORT" &
    TUN_PID=$!
  fi
  PIDS+=("$TUN_PID")
  unset C_TOK
fi

if [ "$D" = 1 ]; then
  mkdir -p "$DATA_DIR/svc-d"
  chmod 700 "$DATA_DIR/svc-d" 2> /dev/null || true
  { [ -n "$CTL_KEY" ] || [ -s "$DATA_DIR/svc-d/svc-e.state" ]; } ||
    die "D=1 requires D_AUTHKEY on first start (state persists in $DATA_DIR/svc-d afterwards)"
  "$BIN_DIR/svc-e" --tun=userspace-networking --statedir="$DATA_DIR/svc-d" \
    --socket="$CTL_SOCK" --port=0 &
  PIDS+=($!)
  for _ in $(seq 1 20); do
    [ -S "$CTL_SOCK" ] && break
    sleep 0.5
  done
  [ -S "$CTL_SOCK" ] || die "mesh agent did not create its control socket"
  UP_ARGS=(--socket="$CTL_SOCK" up --hostname="$D_HOSTNAME" --accept-dns=false --timeout=45s)
  [ -n "$CTL_KEY" ] && UP_ARGS+=(--auth-key="$CTL_KEY")
  [ -n "$D_LOGIN_SERVER" ] && UP_ARGS+=(--login-server="$D_LOGIN_SERVER")
  "$BIN_DIR/svc-d" "${UP_ARGS[@]}" || echo "[warn] 'mesh up' failed (bad key or login server?)" >&2
  unset CTL_KEY
  TN_IP=""
  for _ in $(seq 1 30); do
    TN_IP="$("$BIN_DIR/svc-d" --socket="$CTL_SOCK" ip -4 2> /dev/null | head -1 | tr -d '[:space:]' || true)"
    [[ "$TN_IP" =~ ^100\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]] && break
    TN_IP=""
    sleep 1
  done
  if [ -n "$TN_IP" ]; then
    TN_URI="$P_A_URI$A_PW@$TN_IP:$A_PORT/?$Q#$NODE_NAME-ts-a"
    echo "$TN_URI" >> "$LINKS"
    echo "[ok] Mesh userspace is up ($TN_IP); A link added to $LINKS (address is stable across restarts)"
    if [ -n "$SIGNAL_URL" ] && [ -n "$SIGNAL_TOKEN_FILE" ]; then
      printf '{"ip":"%s","port":"%s","uri":"%s","time":"%s"}' \
        "$TN_IP" "$A_PORT" "$TN_URI" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" |
        SIGNAL_URL="$SIGNAL_URL" SIGNAL_TOKEN_FILE="$SIGNAL_TOKEN_FILE" SIGNAL_CA_BUNDLE="$SIGNAL_CA_BUNDLE" \
          "$SIGNAL_REPORT_SCRIPT" &&
        echo "[ok] mesh A link reported to the signaling server" ||
        echo "[warn] failed to report the mesh link to the signaling server" >&2
    fi
  else
    echo "[warn] Mesh agent started but no 100.x address was assigned (check D_AUTHKEY / D_LOGIN_SERVER)" >&2
  fi
fi

if [ "$C" = 1 ] && [ "$RUN_C" = 1 ] && [ "$FIXED_C" = 0 ]; then
  QDOM=""
  for _ in $(seq 1 45); do
    kill -0 "$TUN_PID" 2> /dev/null || break
    QDOM="$(curl -fsS --max-time 2 "http://$METRICS_ADDR/$P_QT" 2> /dev/null | sed -n 's/.*"hostname" *: *"\([^"]*\)".*/\1/p' || true)"
    [[ "$QDOM" == *".$P_TCF" ]] && break
    QDOM=""
    sleep 2
  done
  if [ -n "$QDOM" ]; then
    c_link "$QDOM"
    echo "[ok] Quick link is up; link added to $LINKS (domain changes on every restart)"
  else echo "[warn] could not obtain a quick hostname yet; check outbound access" >&2; fi
  echo "[warn] quick endpoints are served through an edge worker that breaks streaming download: requests reach this server but no data returns to the client. Use a fixed endpoint (C_TOKEN + C_DOMAIN)." >&2
fi

SUPERVISOR_CLEANUP_FILE="$SIGNAL_TOKEN_FILE" exec perl "$SUPERVISOR_SCRIPT" "${PIDS[@]}"
