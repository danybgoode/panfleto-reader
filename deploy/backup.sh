#!/usr/bin/env bash
# Nightly Postgres dump -> OCI Object Storage.
#
# Authenticates with the instance principal granted by the dynamic group in
# provision.sh, so there are no API keys on this host. Old objects are removed by
# the bucket lifecycle policy (oracle-edge ops/provision.sh), not by this script:
# daily dumps under db/miniflux- after 7 days, Sunday copies under weekly/ after 35.
#
# 15 Dec 2026: 30 daily copies of a dump that grew from 495 to 880 MB in a month
# filled the tenancy's 20 GB Always Free Object Storage and OCI refused every
# tenant's next backup (StorageLimitExceeded). 7 daily + 5 weekly is ~12 copies
# instead of 30, with restore points still reaching back a month.
set -euo pipefail

BUCKET="${BUCKET:-panfleto-backups}"
STAMP="$(date -u +%Y-%m-%dT%H-%M-%SZ)"
LOCAL="/data/panfleto/backups/miniflux-$STAMP.sql.gz"

cd /opt/panfleto/deploy

docker compose exec -T postgres pg_dump -U miniflux --clean --if-exists miniflux \
  | gzip -9 > "$LOCAL"

# A dump that small means pg_dump failed or the database is empty; either way
# it should not silently replace a good backup.
if [ "$(stat -c%s "$LOCAL")" -lt 4096 ]; then
  echo "backup aborted: dump is only $(stat -c%s "$LOCAL") bytes" >&2
  rm -f "$LOCAL"
  exit 1
fi

NS="$(oci os ns get --auth instance_principal --query 'data' --raw-output)"
oci os object put --auth instance_principal \
  --namespace "$NS" --bucket-name "$BUCKET" \
  --name "db/miniflux-$STAMP.sql.gz" \
  --file "$LOCAL" --force >/dev/null
if [ "$(date -u +%u)" = 7 ]; then
  oci os object put --auth instance_principal \
    --namespace "$NS" --bucket-name "$BUCKET" \
    --name "weekly/miniflux-$STAMP.sql.gz" \
    --file "$LOCAL" --force >/dev/null
fi

# Keep only the last 3 locally; the bucket is the real archive.
ls -1t /data/panfleto/backups/miniflux-*.sql.gz | tail -n +4 | xargs -r rm -f

echo "backed up db/miniflux-$STAMP.sql.gz ($(du -h "$LOCAL" | cut -f1))"
