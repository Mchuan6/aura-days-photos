#!/bin/bash
# Materialize binary assets from base64 text so they can travel through
# text-only pushes. Runs as the first build phase, before CompileAssetCatalog.
set -euo pipefail
ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
B64_DIR="$ROOT/scripts/assets-b64"
XC="$ROOT/AuraDaysPhotos/Assets.xcassets"
decode() { # $1 = imageset dir, $2 = filename
  mkdir -p "$XC/$1"
  /usr/bin/base64 -D -i "$B64_DIR/$2.b64" -o "$XC/$1/$2" 2>/dev/null || base64 -d "$B64_DIR/$2.b64" > "$XC/$1/$2"
}
decode "AppIcon.appiconset" "AppIcon-1024.png"
decode "CoastalRail.imageset" "CoastalRail.jpg"
decode "EveningSea.imageset" "EveningSea.jpg"
decode "SeasideCafe.imageset" "SeasideCafe.jpg"
decode "ShoreFlowers.imageset" "ShoreFlowers.jpg"
decode "StationCat.imageset" "StationCat.jpg"
decode "StationStory.imageset" "StationStory.jpg"
decode "StoryFlowers.imageset" "StoryFlowers.jpg"
decode "StoryOcean.imageset" "StoryOcean.jpg"
decode "StoryTicket.imageset" "StoryTicket.jpg"
echo "materialize_assets: 10 assets restored"
