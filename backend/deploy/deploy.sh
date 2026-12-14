#!/usr/bin/env bash
# Ships the committed backend to the VPS and restarts the service.
#   backend/deploy/deploy.sh            deploy HEAD
#   backend/deploy/deploy.sh --setup    also install the systemd unit and nginx site
# One-time server setup (Postgres, Node, FFmpeg, the env file) is in README.md.
set -euo pipefail

HOST=${DEPLOY_HOST:-root@103.176.179.210}
ROOT=/www/mobilevid
SETUP=${1:-}

cd "$(dirname "$0")/.."
if [ -n "$(git status --porcelain -- .)" ]; then
  echo "Commit the backend changes first: only HEAD is deployed." >&2
  exit 1
fi
rev=$(git rev-parse --short HEAD)

echo "Building the admin..."
corepack pnpm --filter @mobilevid/admin build >/dev/null

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# One archive written in one go: tar on Linux reads only the appended part
# of an archive that macOS tar has added to.
mkdir "$tmp/app"
# From the top: in a subfolder git archive keeps only paths under it.
git -C .. archive --format=tar HEAD:backend | tar -xf - -C "$tmp/app"
cp -R admin/dist "$tmp/app/admin/dist"
COPYFILE_DISABLE=1 tar -czf "$tmp/app.tar.gz" --no-xattrs -C "$tmp/app" .

echo "Uploading $rev..."
# Into a folder only root can enter, not /tmp, where another user could
# swap the file before root unpacks it.
ssh "$HOST" "install -d -m 700 -o root -g root $ROOT/incoming"
scp -q "$tmp/app.tar.gz" "$HOST:$ROOT/incoming/$rev.tgz"
if [ "$SETUP" = "--setup" ]; then
  scp -q deploy/mobilevid.service "$HOST:/etc/systemd/system/mobilevid.service"
  scp -q deploy/nginx.conf "$HOST:/etc/nginx/sites-available/mobilevid.tuanquynh.com"
fi

ssh "$HOST" ROOT="$ROOT" REV="$rev" SETUP="$SETUP" 'bash -s' <<'REMOTE'
set -euo pipefail
release=$ROOT/releases/$REV
rm -rf "$release"
mkdir -p "$release"
tar -xzf "$ROOT/incoming/$REV.tgz" -C "$release" --no-same-owner --no-same-permissions
rm "$ROOT/incoming/$REV.tgz"

echo "Installing dependencies..."
cd "$release"
export PATH=$ROOT/node/bin:$PATH COREPACK_ENABLE_DOWNLOAD_PROMPT=0
corepack pnpm install --frozen-lockfile --prod --filter '@mobilevid/service...' >/dev/null

ln -sfn "$release" "$ROOT/app"
if [ "$SETUP" = "--setup" ]; then
  ln -sfn /etc/nginx/sites-available/mobilevid.tuanquynh.com /etc/nginx/sites-enabled/mobilevid.tuanquynh.com
  nginx -t
  systemctl reload nginx
  systemctl daemon-reload
  systemctl enable mobilevid
fi
systemctl restart mobilevid

for _ in $(seq 1 30); do
  if curl -sf http://127.0.0.1:4120/api/v1/health >/dev/null; then
    echo "Live: $REV"
    # Keep this release and the one before, for a quick roll back.
    ls -1dt "$ROOT"/releases/* | tail -n +3 | xargs -r rm -rf
    exit 0
  fi
  sleep 1
done
echo "The service did not come up; see: journalctl -u mobilevid -n 50" >&2
exit 1
REMOTE
