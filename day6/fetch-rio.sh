#!/usr/bin/env sh
set -eu

VERSION=0.1.0
BASE="https://github.com/KVadym-del/RIO/releases/download/v${VERSION}"
DEST="$(dirname "$0")/vendor"

mkdir -p "$DEST"
cd "$DEST"

curl -fsSLO "$BASE/SHA256SUMS"
for flavour in shared-portable static; do
	archive="rio-${VERSION}-linux-${flavour}.tar.gz"
	[ -d "${archive%.tar.gz}" ] && continue
	curl -fsSLO "$BASE/$archive"
	grep " $archive\$" SHA256SUMS | sha256sum -c -
	tar xzf "$archive"
	rm "$archive"
done
