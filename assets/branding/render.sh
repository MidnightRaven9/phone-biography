#!/bin/sh
# Regenerate the Android launcher/splash PNGs from the SVG masters.
# Requires rsvg-convert. Run from anywhere: assets/branding/render.sh
set -euo pipefail

cd "$(dirname "$0")/../.."

res="android/app/src/main/res"
brand="assets/branding"

render() {
  local source="$1" size="$2" target="$3"
  rsvg-convert -w "$size" -h "$size" "$source" -o "$target"
}

# Legacy launcher fallback (used by tooling and pre-adaptive launchers).
for spec in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  density="${spec%%:*}"
  size="${spec##*:}"
  render "$brand/icon.svg" "$size" "$res/mipmap-$density/ic_launcher.png"
done

# Adaptive-icon foreground and monochrome layers (108dp at each density).
for spec in mdpi:108 hdpi:162 xhdpi:216 xxhdpi:324 xxxhdpi:432; do
  density="${spec%%:*}"
  size="${spec##*:}"
  render "$brand/mark.svg" "$size" "$res/mipmap-$density/ic_launcher_foreground.png"
  render "$brand/mark_monochrome.svg" "$size" "$res/mipmap-$density/ic_launcher_monochrome.png"
done

# Splash medallion: 288dp at xxxhdpi, the size Android 12 expects. The legacy
# layer-list scales the same asset down to 192dp.
mkdir -p "$res/drawable-xxxhdpi"
render "$brand/splash_icon.svg" 1152 "$res/drawable-xxxhdpi/splash_icon.png"

echo "Rendered launcher, adaptive, monochrome, and splash assets."
