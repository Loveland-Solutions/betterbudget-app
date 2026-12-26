#!/bin/sh
# Draws the Android launcher icons from the logo's night form
# (assets/logo/prepared/logo-night.svg, made by prepare.py beside it) on the navy tile
# the Mac, Windows and iPhone icons have (design/icon/app_icon.py; ADR 0004 "App icon").
# Writes the adaptive icon's two layers (API 26+) and the plain icons older phones
# use, into android/app/src/main/res. Needs rsvg-convert (brew install librsvg).
set -eu

cd "$(dirname "$0")/.."
res=android/app/src/main/res
logo=../assets/logo/prepared/logo-night.svg
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
[ -r "$logo" ] || { echo "No logo at $logo: run assets/logo/prepared/prepare.py first." >&2; exit 1; }

# The logo as an element to nest: its own <svg>, without the XML declaration, at
# the place and size given (x, y, width, height). It is 0.813 as wide as it is tall.
nested() {
  sed -e '/<?xml/d' \
    -e "s/<svg width=\"[^\"]*\" height=\"[^\"]*\"/<svg x=\"$1\" y=\"$2\" width=\"$3\" height=\"$4\"/" \
    "$logo"
}

# The tile's colors and light, and the logo's soft shadow, as in app_icon.py, for a
# tile of side $2 whose top left corner is at ($1, $1). Android crops the tile itself.
defs() {
  cat <<SVG
  <defs>
    <linearGradient id="tile" gradientUnits="userSpaceOnUse" x1="0" y1="$1" x2="0" y2="$(($1 + $2))">
      <stop offset="0" stop-color="#1D4479"/>
      <stop offset="1" stop-color="#0E2445"/>
    </linearGradient>
    <radialGradient id="light" gradientUnits="userSpaceOnUse" cx="$(($1 + $2 / 2))" cy="$1" r="$(($2 * 9 / 10))">
      <stop offset="0" stop-color="#fff" stop-opacity="0.14"/>
      <stop offset="1" stop-color="#fff" stop-opacity="0"/>
    </radialGradient>
    <filter id="under-logo" x="-20%" y="-20%" width="140%" height="140%">
      <feGaussianBlur in="SourceAlpha" stdDeviation="$3"/>
      <feOffset dy="$3"/>
      <feComponentTransfer><feFuncA type="linear" slope="0.22"/></feComponentTransfer>
      <feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
  </defs>
SVG
}
head='<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"'

# Adaptive layers: a 108 square of which the launcher shows the middle 72 and
# keeps a circle 66 across whatever its mask, so the logo's corners stay inside that.
fg=$(nested 32.4 27.4 43.3 53.2)
case $fg in *'<svg x="'*) ;; *) echo "The logo in $logo isn't the shape this script expects." >&2; exit 1 ;; esac
cat > "$tmp/foreground.svg" <<SVG
$head width="108" height="108" viewBox="0 0 108 108">
$(defs 18 72 0.7)
<g filter="url(#under-logo)">
$fg
</g>
</svg>
SVG
cat > "$tmp/background.svg" <<SVG
$head width="108" height="108" viewBox="0 0 108 108">
$(defs 18 72 0.7)
  <rect width="108" height="108" fill="url(#tile)"/>
  <rect width="108" height="108" fill="url(#light)"/>
</svg>
SVG

# Plain icon: a navy disc with the logo on it.
cat > "$tmp/legacy.svg" <<SVG
$head width="48" height="48" viewBox="0 0 48 48">
$(defs 1 46 0.4)
  <circle cx="24" cy="24" r="23" fill="url(#tile)"/>
  <circle cx="24" cy="24" r="23" fill="url(#light)"/>
<g filter="url(#under-logo)">
$(nested 11.8 9 24.4 30)
</g>
</svg>
SVG

for pair in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  density=${pair%%:*}
  scale=${pair##*:}
  mkdir -p "$res/mipmap-$density"
  rsvg-convert -z "$scale" "$tmp/foreground.svg" -o "$res/mipmap-$density/ic_launcher_foreground.png"
  rsvg-convert -z "$scale" "$tmp/background.svg" -o "$res/mipmap-$density/ic_launcher_background.png"
  rsvg-convert -z "$scale" "$tmp/legacy.svg" -o "$res/mipmap-$density/ic_launcher.png"
done
