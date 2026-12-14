#!/usr/bin/env bash
# Builds the web game and copies it with rsync to a static site. The target comes from .env (git-ignored):
#   DEPLOY_DEST=user@host:/path/to/site/root/   where the server serves the files
#   DEPLOY_OWNER=site-user                      optional: the files' owner on the server
#   DEPLOY_URL=https://example.com/             optional: printed when done
# The server must send the headers listed in README.md, "Web build".
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/.env" ] && set -a && . "$ROOT/.env" && set +a
: "${DEPLOY_DEST:?Set DEPLOY_DEST in .env, e.g. DEPLOY_DEST=user@host:/var/www/abc/}"

"$ROOT/tools/build-web.sh"
rsync -rlt --delete --exclude '*.map' --exclude '*.symbols' --chmod=D755,F644 \
  ${DEPLOY_OWNER:+--chown="$DEPLOY_OWNER:$DEPLOY_OWNER"} "$ROOT/build/site/" "$DEPLOY_DEST"
echo "Deployed $(git -C "$ROOT" rev-parse --short HEAD) to ${DEPLOY_URL:-$DEPLOY_DEST}"
