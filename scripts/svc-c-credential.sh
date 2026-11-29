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
_d(){ printf '%s' "$1" | base64 -d; }
_tt=$(_d 'VFVOTkVMX1RPS0VO')
_tok="$(cat "$CREDENTIALS_DIRECTORY/tun-token")"
[[ -n "$_tok" ]] || {
  echo "svc-c credential is empty" >&2
  exit 1
}
exec env "$_tt=$_tok" "$@"
