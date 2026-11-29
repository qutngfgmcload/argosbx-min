#!/usr/bin/env bash
set -euo pipefail

: "${CREDENTIALS_DIRECTORY:?systemd did not provide a credential directory}"
[[ -r "$CREDENTIALS_DIRECTORY/tun-token" ]] || {
  echo "svc-c credential is unavailable" >&2
  exit 1
}
[[ $# -gt 0 ]] || {
  echo "svc-c command is missing" >&2
  exit 2
}
TUNNEL_TOKEN="$(< "$CREDENTIALS_DIRECTORY/tun-token")"
[[ -n "$TUNNEL_TOKEN" ]] || {
  echo "svc-c credential is empty" >&2
  exit 1
}
export TUNNEL_TOKEN
exec "$@"
