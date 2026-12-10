#!/usr/bin/env bash
# Check the Slack tokens stored in an env file: whom they belong to and which
# scopes they carry. Never prints the tokens themselves.
#
# Usage:  bash check-token.sh <env-file>
#         e.g. bash check-token.sh ~/.batsg-connections-secrets/connections/<owner>/slack/.env
#         The file may define SLACK_USER_TOKEN and/or SLACK_BOT_TOKEN.
# Needs:  curl, jq
# Guide:  README.md (Step 5)
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <env-file>" >&2
  exit 2
fi
env_file="$1"
if [ ! -f "$env_file" ]; then
  echo "Not found: $env_file" >&2
  exit 1
fi
if [ "$(tr -dc '\r' < "$env_file" | wc -c)" -gt 0 ]; then
  echo "Warning: $env_file has CRLF line endings — convert it to LF:" >&2
  echo "  tr -d '\\r' < \"$env_file\" > \"$env_file.tmp\" && mv \"$env_file.tmp\" \"$env_file\"" >&2
fi

set -a
# shellcheck disable=SC1090
. "$env_file"
set +a

headers="$(mktemp)"
trap 'rm -f "$headers"' EXIT

check() {
  local name="$1" token="${2:-}"
  echo "== $name"
  if [ -z "$token" ]; then
    echo "   (not set)"
    return
  fi
  curl -sS -D "$headers" -H "Authorization: Bearer $token" https://slack.com/api/auth.test |
    jq '{ok, error, url, team, team_id, user, user_id, bot_id} | with_entries(select(.value != null))'
  # Every Web API response lists the token's scopes in the x-oauth-scopes header.
  grep -i '^x-oauth-scopes:' "$headers" | tr -d '\r' | sed 's/^[^:]*: */   scopes: /' || true
}

check SLACK_USER_TOKEN "${SLACK_USER_TOKEN:-}"
check SLACK_BOT_TOKEN "${SLACK_BOT_TOKEN:-}"
