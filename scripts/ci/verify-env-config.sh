#!/usr/bin/env bash
# Validates environment variables and writes a strict JSON config file for
# Flutter's --dart-define-from-file flag. Fails fast on missing/unsafe values.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <dev|staging|prod> <output_json_path>" >&2
  exit 1
fi

TARGET_ENV="$1"
OUTPUT_PATH="$2"

case "$TARGET_ENV" in
  dev|staging|prod) ;;
  *)
    echo "ERROR: Invalid environment '$TARGET_ENV'. Expected dev, staging, or prod." >&2
    exit 1
    ;;
esac

SUPABASE_URL="${SUPABASE_URL:-}"
SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-}"
REVENUECAT_API_KEY_IOS="${REVENUECAT_API_KEY_IOS:-}"
REVENUECAT_API_KEY_ANDROID="${REVENUECAT_API_KEY_ANDROID:-}"
SENTRY_DSN="${SENTRY_DSN:-}"
FORBIDDEN_SUPABASE_URL="${FORBIDDEN_SUPABASE_URL:-}"

export TARGET_ENV OUTPUT_PATH SUPABASE_URL SUPABASE_ANON_KEY \
  REVENUECAT_API_KEY_IOS REVENUECAT_API_KEY_ANDROID SENTRY_DSN \
  FORBIDDEN_SUPABASE_URL

python3 - <<'PY'
import json
import os
import sys
from urllib.parse import urlparse

env = os.environ["TARGET_ENV"]
out_path = os.environ["OUTPUT_PATH"]
supabase_url = os.environ["SUPABASE_URL"].strip()
anon_key = os.environ["SUPABASE_ANON_KEY"].strip()
rc_ios = os.environ["REVENUECAT_API_KEY_IOS"].strip()
rc_android = os.environ["REVENUECAT_API_KEY_ANDROID"].strip()
sentry_dsn = os.environ["SENTRY_DSN"].strip()
forbidden_url = os.environ["FORBIDDEN_SUPABASE_URL"].strip()

errors = []

if not supabase_url:
    errors.append(f"SUPABASE_URL is required for '{env}'.")
else:
    parsed = urlparse(supabase_url)
    host = (parsed.hostname or "").lower()
    if parsed.scheme not in ("http", "https") or not host:
        errors.append(f"SUPABASE_URL is not a valid HTTP(S) URL: {supabase_url!r}")
    if env in ("staging", "prod"):
        if parsed.scheme != "https":
            errors.append(f"SUPABASE_URL must use https:// in '{env}'.")
        if host in ("localhost", "127.0.0.1", "10.0.2.2", "::1"):
            errors.append(f"SUPABASE_URL cannot point to localhost ({host!r}) in '{env}'.")
    if env == "prod" and ("staging" in host or "-dev" in host or host.startswith("dev.")):
        errors.append(f"SUPABASE_URL host {host!r} looks like a non-production environment.")

if forbidden_url and supabase_url.rstrip("/") == forbidden_url.rstrip("/"):
    errors.append(
        f"SUPABASE_URL for '{env}' matches the forbidden cross-environment URL."
    )

if (
    not anon_key
    or anon_key == "your_supabase_anon_key_here"
    or "_PLACEHOLDER" in anon_key.upper()
):
    errors.append("SUPABASE_ANON_KEY is missing or still uses a placeholder.")

if env == "prod":
    if not sentry_dsn:
        errors.append("SENTRY_DSN is required for 'prod' builds.")
    else:
        dsn = urlparse(sentry_dsn)
        if dsn.scheme != "https" or not dsn.hostname:
            errors.append("SENTRY_DSN must be a valid https:// URL in 'prod'.")
elif sentry_dsn:
    dsn = urlparse(sentry_dsn)
    if dsn.scheme != "https" or not dsn.hostname:
        errors.append("SENTRY_DSN must be a valid https:// URL when provided.")

if errors:
    print(f"ERROR: Environment validation failed for '{env}':", file=sys.stderr)
    for err in errors:
        print(f"  - {err}", file=sys.stderr)
    sys.exit(1)

os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
payload = {
    "APP_ENV": env,
    "SUPABASE_URL": supabase_url,
    "SUPABASE_ANON_KEY": anon_key,
    "REVENUECAT_API_KEY_IOS": rc_ios,
    "REVENUECAT_API_KEY_ANDROID": rc_android,
    "SENTRY_DSN": sentry_dsn,
}
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(payload, f, indent=2)
    f.write("\n")

os.chmod(out_path, 0o600)
print(f"Validated and wrote {env} config to {out_path}")
PY
