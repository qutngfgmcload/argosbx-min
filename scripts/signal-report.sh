#!/usr/bin/env bash
set -euo pipefail

SIGNAL_URL="${SIGNAL_URL:-}"
SIGNAL_TOKEN_FILE="${SIGNAL_TOKEN_FILE:-}"
SIGNAL_CA_BUNDLE="${SIGNAL_CA_BUNDLE:-}"
[[ "$SIGNAL_URL" =~ ^https:// ]] || {
  echo "[signal] SIGNAL_URL must use HTTPS" >&2
  exit 2
}
[[ -n "$SIGNAL_TOKEN_FILE" && -r "$SIGNAL_TOKEN_FILE" ]] || {
  echo "[signal] token file is unavailable" >&2
  exit 2
}

SIGNAL_TOKEN="$(< "$SIGNAL_TOKEN_FILE")"
[[ -n "$SIGNAL_TOKEN" ]] || {
  echo "[signal] token file is empty" >&2
  exit 2
}
export -n SIGNAL_TOKEN
PAYLOAD="$(cat)"
[[ -n "$PAYLOAD" ]] || {
  echo "[signal] report payload is empty" >&2
  exit 2
}

CURL_ARGS=(-fsS --max-time 15 -o /dev/null -X POST "$SIGNAL_URL" -H "Content-Type: application/json" --data-binary @-)
if [[ -n "$SIGNAL_CA_BUNDLE" ]]; then
  [[ -r "$SIGNAL_CA_BUNDLE" ]] || {
    echo "[signal] CA bundle is unavailable" >&2
    exit 2
  }
  CURL_ARGS+=(--cacert "$SIGNAL_CA_BUNDLE")
fi

printf '%s' "$PAYLOAD" | curl --config <(printf 'header = "Authorization: Bearer %s"\n' "$SIGNAL_TOKEN") "${CURL_ARGS[@]}"
