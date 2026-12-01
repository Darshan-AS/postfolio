#!/usr/bin/env bash
# Ensures the local Supabase stack is running, all migrations are applied,
# seed data is present & from the current IST month, and (with --android)
# forwards port 54321 to every connected Android device via `adb reverse`.
#
# Works identically on macOS and Linux, and resolves `supabase` from PATH or
# falls back to `npx supabase`.
#
# Usage:
#   tool/ensure_local_stack.sh [--android] [--no-reset]

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

FORWARD_ANDROID=false
ALLOW_RESET=true

for arg in "$@"; do
  case "$arg" in
    --android) FORWARD_ANDROID=true ;;
    --no-reset) ALLOW_RESET=false ;;
    -h|--help)
      echo "Usage: tool/ensure_local_stack.sh [--android] [--no-reset]"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

# 1. Resolve Supabase CLI (PATH -> cached npx -> npx).
if command -v supabase >/dev/null 2>&1; then
  SUPABASE_CMD=(supabase)
elif command -v npx >/dev/null 2>&1; then
  if npx --no-install supabase --version >/dev/null 2>&1; then
    SUPABASE_CMD=(npx --no-install supabase)
  else
    SUPABASE_CMD=(npx --yes supabase)
  fi
else
  echo "Error: Neither 'supabase' nor 'npx' is installed." >&2
  echo "Install Supabase CLI (https://supabase.com/docs/guides/cli/getting-started) or Node.js." >&2
  exit 1
fi

# 2. Verify Docker daemon is running.
if ! command -v docker >/dev/null 2>&1; then
  echo "Error: 'docker' is not installed." >&2
  exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Error: Docker daemon is not running. Start Docker Desktop (or 'sudo systemctl start docker') and try again." >&2
  exit 1
fi

# 3. Start local Supabase stack if not already healthy on port 54321.
HEALTH_URL="http://127.0.0.1:54321/auth/v1/health"
if ! curl -fsS --max-time 3 -o /dev/null "$HEALTH_URL"; then
  echo "Local Supabase is not running. Starting stack (${SUPABASE_CMD[*]} start)..."
  "${SUPABASE_CMD[@]}" start
  if ! curl -fsS --max-time 5 -o /dev/null "$HEALTH_URL"; then
    echo "Error: Local Supabase did not become healthy at $HEALTH_URL." >&2
    exit 1
  fi
fi

# 4. Check migrations & seed freshness against supabase_db_postfolio.
DB_CONTAINER="supabase_db_postfolio"
NEEDS_RESET=false
RESET_REASON=""

if ! docker ps --format '{{.Names}}' | grep -qx "$DB_CONTAINER"; then
  echo "Error: Container '$DB_CONTAINER' is not running." >&2
  exit 1
fi

EXPECTED_VERSIONS="$(
  for f in supabase/migrations/*.sql; do
    [ -e "$f" ] || continue
    basename "$f" | cut -d_ -f1
  done | sort
)"

APPLIED_VERSIONS="$(
  docker exec "$DB_CONTAINER" psql -U postgres -d postgres -tAc \
    "SELECT version FROM supabase_migrations.schema_migrations ORDER BY version;" \
    2>/dev/null | tr -d ' \t\r' | sed '/^$/d' | sort || true
)"

if [ "$EXPECTED_VERSIONS" != "$APPLIED_VERSIONS" ]; then
  NEEDS_RESET=true
  RESET_REASON="local DB migrations are out of sync with supabase/migrations/"
fi

if [ "$NEEDS_RESET" = false ]; then
  CUSTOMER_COUNT="$(
    docker exec "$DB_CONTAINER" psql -U postgres -d postgres -tAc \
      "SELECT count(*) FROM public.customers;" 2>/dev/null | tr -d '[:space:]' || echo "0"
  )"
  if [ "${CUSTOMER_COUNT:-0}" -eq 0 ]; then
    NEEDS_RESET=true
    RESET_REASON="seed data is missing (0 customers)"
  fi
fi

if [ "$NEEDS_RESET" = false ]; then
  SEED_MONTH_CURRENT="$(
    docker exec "$DB_CONTAINER" psql -U postgres -d postgres -tAc \
      "SELECT COALESCE(to_char(max(created_at) AT TIME ZONE 'Asia/Kolkata', 'YYYY-MM') = to_char(now() AT TIME ZONE 'Asia/Kolkata', 'YYYY-MM'), false) FROM public.rd_transactions;" \
      2>/dev/null | tr -d '[:space:]' || echo "f"
  )"
  if [ "$SEED_MONTH_CURRENT" != "t" ]; then
    NEEDS_RESET=true
    RESET_REASON="seed data is from a previous month"
  fi
fi

if [ "$NEEDS_RESET" = true ]; then
  if [ "$ALLOW_RESET" = true ]; then
    echo "Resetting local database ($RESET_REASON)..."
    "${SUPABASE_CMD[@]}" db reset
  else
    echo "Warning: Local DB needs reset ($RESET_REASON), skipped due to --no-reset."
  fi
else
  echo "Local Supabase is running, migrations are synced, and seed data is current."
fi

# 5. Forward port 54321 to every connected Android device (USB & Wireless Debugging).
if [ "$FORWARD_ANDROID" = true ]; then
  if ! command -v adb >/dev/null 2>&1; then
    echo "Warning: 'adb' not found on PATH; skipping Android port forwarding." >&2
    exit 0
  fi
  FORWARDED=0
  while IFS= read -r device; do
    [ -n "$device" ] || continue
    adb -s "$device" reverse tcp:54321 tcp:54321 >/dev/null
    echo "Port 54321 on $device now reaches local Supabase."
    FORWARDED=$((FORWARDED + 1))
  done < <(adb devices | awk 'NR > 1 && $2 == "device" { print $1 }')

  if [ "$FORWARDED" -eq 0 ]; then
    echo "No connected Android devices found for adb reverse."
  fi
fi
