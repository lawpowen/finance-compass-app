#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ENV_FILE=${FINANCE_RUNTIME_ENV:-"$HOME/finance-compass-deploy/runtime.env"}

if [ ! -f "$ENV_FILE" ]; then
  echo "Error: runtime env file not found: $ENV_FILE" >&2
  exit 1
fi

AI_PROVIDER=$(awk -F= '
  { gsub(/\r$/, "") }
  $0 ~ /^[[:space:]]*FINANCE_AI_PROVIDER=/ {
    sub(/^[^=]*=/, "")
    gsub(/^[[:space:]]+|[[:space:]]+$/, "")
    gsub(/^["'\'']|["'\'']$/, "")
    val = $0
  }
  END { print val }
' "$ENV_FILE")

case "$AI_PROVIDER" in
  agy_hydrogen)
    OVERLAY="$SCRIPT_DIR/compose.agy.yml"
    if [ ! -f "$OVERLAY" ]; then
      echo "Error: missing required overlay for agy_hydrogen: $OVERLAY" >&2
      exit 1
    fi
    exec sudo -n docker compose --project-name finance-compass --env-file "$ENV_FILE" -f "$SCRIPT_DIR/compose.yml" -f "$OVERLAY" "$@"
    ;;
  codex_terra)
    OVERLAY="$SCRIPT_DIR/compose.codex.yml"
    if [ ! -f "$OVERLAY" ]; then
      echo "Error: missing required overlay for codex_terra: $OVERLAY" >&2
      exit 1
    fi
    exec sudo -n docker compose --project-name finance-compass --env-file "$ENV_FILE" -f "$SCRIPT_DIR/compose.yml" -f "$OVERLAY" "$@"
    ;;
  *)
    exec sudo -n docker compose --project-name finance-compass --env-file "$ENV_FILE" -f "$SCRIPT_DIR/compose.yml" "$@"
    ;;
esac
