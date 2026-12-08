#!/usr/bin/env sh
set -eu

VERSION=0.1.0
BASE="https://github.com/KVadym-del/RIO/releases/download/v${VERSION}"
DEST="$(dirname "$0")/vendor"

case "$(uname -s)" in
	Linux) platform=linux ext=tar.gz ;;
	MINGW* | MSYS* | CYGWIN*) platform=windows ext=zip ;;
	*) echo "no RIO build for $(uname -s)" >&2; exit 1 ;;
esac

mkdir -p "$DEST"
cd "$DEST"

archive="rio-${VERSION}-${platform}-shared-portable.${ext}"
[ -d "${archive%.${ext}}" ] && exit 0
curl -fsSLO "$BASE/SHA256SUMS"
curl -fsSLO "$BASE/$archive"
grep " $archive\$" SHA256SUMS | sha256sum -c -
case "$ext" in
	zip) unzip -q "$archive" ;;
	*) tar xzf "$archive" ;;
esac
rm "$archive"
