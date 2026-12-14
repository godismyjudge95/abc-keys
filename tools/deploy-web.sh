#!/usr/bin/env bash
# Builds the web game and copies it into its static site on the CloudPanel VM, which NPM serves as abc.woven.family.
# Needs SSH as root to the VM. The site itself is made once; see README.md, "Web".
set -euo pipefail

HOST="${DEPLOY_HOST:-root@10.0.5.20}"
DOMAIN="${DEPLOY_DOMAIN:-abc.woven.family}"
SITE_USER="${DEPLOY_SITE_USER:-woven-abc}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

"$ROOT/tools/build-web.sh"
rsync -rlt --delete --exclude '*.map' --exclude '*.symbols' --chown="$SITE_USER:$SITE_USER" --chmod=D755,F644 \
  "$ROOT/build/site/" "$HOST:/home/$SITE_USER/htdocs/$DOMAIN/"
echo "Deployed $(git -C "$ROOT" rev-parse --short HEAD) to https://$DOMAIN/"
