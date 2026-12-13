#!/bin/sh
#
# download a pocketbase release
#
# PocketBase moved from GitHub to a BugStage instance (https://ganigeorgiev.com/pocketbase/pocketbase).
# The lookup below mirrors the official `update` plugin (plugins/update in the pocketbase repo):
# query the `releases` collection of the "default" channel and download the matching
# file via the PocketBase files API.
#
# Env:
#   PB_VERSION  version to download, e.g. 0.43.1 (empty or "latest" = newest release)
#   PB_ARCH     amd64 | arm64 | arm/armv7 (default: amd64)
#   PB_DEST     directory to extract into (default: /app)
#
set -eu

PB_BASE_URL="${PB_BASE_URL:-https://ganigeorgiev.com}"
PB_PROJECT="${PB_PROJECT:-pocketbase}"
PB_REPOSITORY="${PB_REPOSITORY:-pocketbase}"
PB_CHANNEL="${PB_CHANNEL:-default}"
PB_VERSION="${PB_VERSION:-latest}"
PB_ARCH="${PB_ARCH:-amd64}"
PB_DEST="${PB_DEST:-/app}"

case "$PB_ARCH" in
    arm|armv7) PB_ARCH=armv7 ;;
esac
PB_ARCH_SUFFIX="_linux_${PB_ARCH}.zip"

FILTER="channel.name=\"${PB_CHANNEL}\" && channel.repository.name=\"${PB_REPOSITORY}\" && channel.repository.project.name=\"${PB_PROJECT}\""
if [ "$PB_VERSION" != "latest" ]; then
    FILTER="${FILTER} && tag=\"v${PB_VERSION#v}\""
fi

WORKDIR="$(mktemp -d)"
RELEASE_JSON="${WORKDIR}/release.json"
curl -fsSLG -o "$RELEASE_JSON" "${PB_BASE_URL}/api/collections/releases/records" \
    --data-urlencode "perPage=1" \
    --data-urlencode "skipTotal=1" \
    --data-urlencode "sort=-semver" \
    --data-urlencode "filter=${FILTER}"

RELEASE_ID="$(jq -er '.items[0].id' "$RELEASE_JSON")"
RELEASE_COLLECTION="$(jq -er '.items[0].collectionName' "$RELEASE_JSON")"
RELEASE_VERSION="$(jq -er '.items[0].tag | ltrimstr("v")' "$RELEASE_JSON")"
PB_FILE="$(jq -er --arg s "$PB_ARCH_SUFFIX" '[.items[0].files[] | select(endswith($s))][0]' "$RELEASE_JSON")"
echo "Pocketbase Version $RELEASE_VERSION ($PB_FILE)"

FILES_URL="${PB_BASE_URL}/api/files/${RELEASE_COLLECTION}/${RELEASE_ID}"
curl -fsSL -o "${WORKDIR}/${PB_FILE}" "${FILES_URL}/${PB_FILE}"

# verify checksum if the release provides one
if jq -e '.items[0].files | index("checksums.txt")' "$RELEASE_JSON" > /dev/null; then
    curl -fsSL -o "${WORKDIR}/checksums.txt" "${FILES_URL}/checksums.txt"
    (cd "$WORKDIR" && grep " ${PB_FILE}\$" checksums.txt | sha256sum -c -)
fi

mkdir -p "$PB_DEST"
unzip -o "${WORKDIR}/${PB_FILE}" -d "$PB_DEST"
rm -rf "$WORKDIR"
echo "Successfully downloaded and unzipped to $PB_DEST"
