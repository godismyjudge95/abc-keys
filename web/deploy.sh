#!/usr/bin/env bash
# Builds the web game and copies it into its static site on the CloudPanel VM, which NPM serves as abc.woven.family.
# Needs SSH as root to the VM. The site itself is made once; see README.md, "Web".
set -euo pipefail

HOST="${DEPLOY_HOST:-root@10.0.5.20}"
DOMAIN="${DEPLOY_DOMAIN:-abc.woven.family}"
SITE_USER="${DEPLOY_SITE_USER:-woven-abc}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/web/build/dist/js/productionExecutable/"

"$ROOT/gradlew" -p "$ROOT" -q :web:jsBrowserDistribution
rsync -rlt --delete --exclude '*.map' --chown="$SITE_USER:$SITE_USER" --chmod=D755,F644 \
  "$DIST" "$HOST:/home/$SITE_USER/htdocs/$DOMAIN/"
echo "Deployed $(git -C "$ROOT" rev-parse --short HEAD) to https://$DOMAIN/"
