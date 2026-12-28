#!/bin/sh
# Runs the secret or dependency scan in Docker, or searches a built app for server
# keys, the same way locally and in CI.
# Usage, from the repository root: sh tool/scan.sh secrets|dependencies|app <file.apk>
set -eu

gitleaks=ghcr.io/gitleaks/gitleaks:v8.30.1@sha256:c00b6bd0aeb3071cbcb79009cb16a60dd9e0a7c60e2be9ab65d25e6bc8abbb7f
osv=ghcr.io/google/osv-scanner:v2.8.1@sha256:d643fe87a1690564aad3675d994a2b602b03ac8284f54ee832b2222d0c0c2612

# Git Bash on Windows rewrites /repo into a Windows path unless told not to.
export MSYS_NO_PATHCONV=1
root=$(pwd -W 2>/dev/null || pwd)

case "${1:-}" in
  secrets)
    # Scans every commit. --redact keeps a found secret out of the log.
    docker run --rm -v "$root:/repo:ro" "$gitleaks" git /repo --redact --verbose
    ;;
  dependencies)
    docker run --rm -v "$root:/repo:ro" "$osv" scan source \
      --lockfile=/repo/pubspec.lock --lockfile=/repo/pnpm-lock.yaml
    ;;
  app)
    # Nothing here is printed, because it could be a key.
    names='GEOAPIFY|api\.geoapify\.com|sb_secret_[A-Za-z0-9_-]{20,}|SERVICE_ROLE_KEY'
    if unzip -p "$2" | grep -aqE "$names"; then
      echo "$2 names a service or a key that belongs on the server" >&2
      exit 1
    fi
    # On a computer with a real key, look for the key itself too.
    key=$(sed -n 's/^GEOAPIFY_KEY="\{0,1\}\([A-Za-z0-9]*\).*/\1/p' supabase/functions/.env 2>/dev/null || true)
    if [ -n "$key" ] && unzip -p "$2" | grep -aqF "$key"; then
      echo "$2 holds the map key" >&2
      exit 1
    fi
    echo "No server key in $2"
    ;;
  *)
    echo "Usage: sh tool/scan.sh secrets|dependencies|app <file.apk>" >&2
    exit 2
    ;;
esac
