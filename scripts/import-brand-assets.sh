#!/bin/zsh
# Copies the brand art Stepbop uses from the handoff bundle into the asset catalog.
# Source: _reference/handoff/brand/premium-2026-11-30 (Brand Bot, Nov 30). Never edits the originals.
# Not copied: 04-hero (not for the app), old ios/resources PNGs (stale).
set -euo pipefail
ROOT=${0:A:h:h}
B="$ROOT/_reference/handoff/brand/premium-2026-11-30"
A="$ROOT/Stepbop/Resources/Assets.xcassets"
[ -d "$B" ] || { echo "Brand bundle missing at $B"; exit 1; }
mkdir -p "$A"
info='"info" : { "author" : "xcode", "version" : 1 }'
echo "{ $info }" > "$A/Contents.json"

imageset() { # name, file, [preserve vector]
  local name=$1 file=$2 dir="$A/$1.imageset"
  rm -rf "$dir"; mkdir -p "$dir"; cp "$file" "$dir/"
  local props=''
  [[ "${3:-}" == vector ]] && props=', "properties" : { "preserves-vector-representation" : true }'
  echo "{ \"images\" : [ { \"filename\" : \"${file:t}\", \"idiom\" : \"universal\" } ], $info$props }" > "$dir/Contents.json"
}

# App icon: light (default), dark, tinted, single 1024 size.
I="$A/AppIcon.appiconset"; rm -rf "$I"; mkdir -p "$I"
cp "$B/07-icon/stepbop-icon-light-1024.png" "$B/07-icon/stepbop-icon-dark-1024.png" "$B/07-icon/stepbop-icon-tinted-1024.png" "$I/"
cat > "$I/Contents.json" <<JSON
{ "images" : [
  { "filename" : "stepbop-icon-light-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
  { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "filename" : "stepbop-icon-dark-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
  { "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ], "filename" : "stepbop-icon-tinted-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
], $info }
JSON

# Launch screen background: cream, night navy in dark mode.
C="$A/LaunchBackground.colorset"; rm -rf "$C"; mkdir -p "$C"
cat > "$C/Contents.json" <<JSON
{ "colors" : [
  { "color" : { "color-space" : "srgb", "components" : { "red" : "0xFB", "green" : "0xF6", "blue" : "0xEE", "alpha" : "1.000" } }, "idiom" : "universal" },
  { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "color" : { "color-space" : "srgb", "components" : { "red" : "0x1D", "green" : "0x1B", "blue" : "0x3A", "alpha" : "1.000" } }, "idiom" : "universal" }
], $info }
JSON

# Launch Hummi: 80 pt tall.
L="$A/LaunchHummi.imageset"; rm -rf "$L"; mkdir -p "$L"
cp "$B/01-wordmark/stepbop-wordmark-hummi-only-h240.png" "$L/hummi@3x.png"
sips -Z 160 "$L/hummi@3x.png" --out "$L/hummi@2x.png" >/dev/null
sips -Z 80 "$L/hummi@3x.png" --out "$L/hummi@1x.png" >/dev/null
cat > "$L/Contents.json" <<JSON
{ "images" : [
  { "filename" : "hummi@1x.png", "idiom" : "universal", "scale" : "1x" },
  { "filename" : "hummi@2x.png", "idiom" : "universal", "scale" : "2x" },
  { "filename" : "hummi@3x.png", "idiom" : "universal", "scale" : "3x" }
], $info }
JSON

imageset NowPlayingArt "$B/07-icon/stepbop-icon-light-1024.png"
imageset NotificationIcon "$B/07-icon/stepbop-icon-light-180.png"
imageset WordmarkDay "$B/01-wordmark/stepbop-wordmark-header-bar-day-ink.svg" vector
# Night wordmark without its navy backing rect (the screen is already night navy).
TMP=$(mktemp -d)
sed 's|<rect x="0" y="0" width="999" height="200" fill="#1D1B3A"/>||' "$B/01-wordmark/stepbop-wordmark-header-bar-night-on-navy.svg" > "$TMP/stepbop-wordmark-header-bar-night.svg"
imageset WordmarkNight "$TMP/stepbop-wordmark-header-bar-night.svg" vector
rm -rf "$TMP"

# Today props (prop-only tiles, day and night) and earned stickers.
for key in bath bedtime wake hands teeth dressed shoes custom; do
  for t in day night; do
    imageset "Prop-$key-$t" "$B/03-routines/props/tile-$key-$t.svg" vector
  done
done
for key in bath bedtime wake hands teeth dressed shoes generic; do
  imageset "Sticker-$key" "$B/06-stickers/sticker-$key.svg" vector
done
for s in offline error loading empty; do
  for t in day night; do
    imageset "State-$s-$t" "$B/05-states/state-$s-$t.svg" vector
  done
done
echo "Imported brand assets into ${A#$ROOT/}"
