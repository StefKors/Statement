#!/bin/bash
# Build a Debug copy of Statement, capture every screenshot state and compose the results.
# See README.md next to this script.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
OUT="${SCREENSHOT_OUT:-$ROOT/Screenshots}"
DERIVED="${SCREENSHOT_DERIVED:-${TMPDIR:-/tmp}/statement-screenshots}"
MAC_APP="$DERIVED/Build/Products/Debug/Statement.app"
# A bundle id of its own keeps these runs away from the settings and data of an installed copy.
MAC_BUNDLE="com.stefkors.Statement.screenshots"
ICON="$ROOT/Statement/Assets.xcassets/AppIcon.appiconset/Large Icon1024.png"

# state name, then file name
STATES="empty:01-empty stacked:02-stacked side-by-side:03-side-by-side filter:04-filter"
APPEARANCES="light dark"

BUILD=1
FRAMES=1
SELECTED=()
MAC_PID=""

log()  { printf '\033[1m▸ %s\033[0m\n' "$*"; }
warn() { printf '\033[33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: Scripts/screenshots/make_screenshots.sh [options]

Builds a Debug copy of Statement and captures its window in every state, light and
dark, with its shadow and a transparent background.

Options:
  --state NAME     Limit to one state; repeatable. Names:
                   empty, stacked, side-by-side, filter
  --skip-frames    Skip the versions composed on a backdrop.
  --no-build       Reuse the app already in $SCREENSHOT_DERIVED.
  -h, --help       Show this help.

Environment:
  SCREENSHOT_OUT       Output root (default: ./Screenshots)
  SCREENSHOT_DERIVED   DerivedData path (default: $TMPDIR/statement-screenshots)
EOF
}

cleanup() {
  if [[ -n "$MAC_PID" ]]; then kill "$MAC_PID" 2>/dev/null || true; fi
}
trap cleanup EXIT

# --- Mac ---------------------------------------------------------------------

quit_mac_app() {
  # Matched by its full path, so an installed copy of the app is never touched.
  [[ -n "$MAC_PID" ]] || MAC_PID="$(pgrep -f "^$MAC_APP/Contents/MacOS/" | head -1 || true)"
  [[ -n "$MAC_PID" ]] || return 0
  kill "$MAC_PID" 2>/dev/null || true
  while kill -0 "$MAC_PID" 2>/dev/null; do sleep 0.1; done
  MAC_PID=""
}

capture_mac() {
  local appearance="$1" state="$2" target="$3" file="$4" shot previous output window="" attempt settled=0
  shot="$DERIVED/shots/mac-$appearance-$state.png"
  previous="$shot.previous"
  output="$DERIVED/shots/mac-$appearance-$state.log"
  rm -f "$shot" "$previous"
  : >"$output"
  # In the background: the app must not take the keyboard away from whoever is using the Mac.
  open -g -n --stdout "$output" --stderr "$output" --env STATEMENT_SCREENSHOT_STATE="$state" \
    --env SCREENSHOT_APPEARANCE="$appearance" --env STATEMENT_SCREENSHOT_PHOTO="$SCRIPT_DIR/photo.jpg" "$MAC_APP" --args -AppleAccentColor 4 \
    -ApplePersistenceIgnoreState YES -AppleLanguages "(en)" -AppleLocale en_US || die "Could not open $MAC_APP"
  # The app prints the number of its window and its own process once the state is on screen.
  local word=""
  for attempt in $(seq 1 300); do
    read -r word window MAC_PID < <(grep '^SCREENSHOT_WINDOW ' "$output" | tail -1) || true
    [[ -z "$word" ]] || break
    sleep 0.2
  done
  [[ -n "$word" ]] || { tail -20 "$output" >&2; quit_mac_app; die "$state never showed its window; see $output"; }
  # Only this window, with its shadow, once it has stopped moving.
  for attempt in $(seq 1 20); do
    screencapture -x -l"$window" "$shot" 2>/dev/null && [[ -s "$shot" ]] \
      || die "Could not capture the window. Allow Screen Recording for your terminal in System Settings."
    if [[ -f "$previous" ]] && same_pixels "$shot" "$previous"; then settled=1; break; fi
    mv "$shot" "$previous"
    sleep 0.5
  done
  [[ "$settled" -eq 1 ]] || die "mac $appearance $state never stopped moving"
  quit_mac_app
  finish_png "$shot" "$target" "" || die "Bad capture for $state"
}

# screencapture stores the time in the file, so compare the pictures themselves.
same_pixels() {
  python3 -c '
import sys
from PIL import Image
a, b = (Image.open(p).convert("RGBA") for p in sys.argv[1:])
sys.exit(a.size != b.size or a.tobytes() != b.tobytes())' "$1" "$2"
}

composed_path() {
  local relative="${1#"$OUT"/}"
  echo "$OUT/composed/${relative%.png}.jpg"
}

# Put a window on a backdrop in the app's own colours, at the Mac App Store size.
compose_mac() {
  local appearance="$1" source; shift
  for source in "$@"; do
    python3 - "$source" "$(composed_path "$source")" "$appearance" <<'PY' || die "Could not compose $source"
import os, sys
from PIL import Image
source, target, appearance = sys.argv[1:]
os.makedirs(os.path.dirname(target), exist_ok=True)
WIDTH, HEIGHT = 2880, 1800
TOP, BOTTOM = {"light": ((250, 236, 190), (240, 196, 92)), "dark": ((58, 46, 16), (12, 10, 6))}[appearance]
ramp = Image.new("RGB", (1, HEIGHT))
ramp.putdata([tuple(round(a + (b - a) * y / (HEIGHT - 1)) for a, b in zip(TOP, BOTTOM)) for y in range(HEIGHT)])
page = ramp.resize((WIDTH, HEIGHT))
window = Image.open(source)
scale = min(1, WIDTH * 0.94 / window.width, HEIGHT * 0.94 / window.height)
if scale < 1:
    window = window.resize((round(window.width * scale), round(window.height * scale)), Image.LANCZOS)
page.paste(window, ((WIDTH - window.width) // 2, (HEIGHT - window.height) // 2), window)
page.save(target, optimize=True, quality=90, subsampling=0)
PY
  done
}

# --- Shared ------------------------------------------------------------------

# Check a capture is not blank and has the expected size, then save it as a small PNG.
finish_png() {
  mkdir -p "$(dirname "$2")"
  python3 - "$1" "$2" "$3" <<'PY'
import io, sys
from PIL import Image, ImageCms
source, target, size = sys.argv[1:]
image = Image.open(source)
# Captures are in the display's own colours. Every file is plain sRGB, so colours match everywhere.
profile = image.info.get("icc_profile")
if profile:
    alpha = image.convert("RGBA").getchannel("A")
    image = ImageCms.profileToProfile(image.convert("RGB"), ImageCms.ImageCmsProfile(io.BytesIO(profile)),
                                      ImageCms.createProfile("sRGB"))
    image.putalpha(alpha)
if size:
    image = image.convert("RGB")
    if "%dx%d" % image.size != size:
        sys.exit("%s is %dx%d, expected %s" % (target, *image.size, size))
    # Leave out the status bar: a launch screen is one flat colour below it.
    body = image.crop((0, 200, image.width, image.height - 100))
else:
    image = image.convert("RGBA")
    solid = image.getchannel("A").point(lambda a: 255 if a == 255 else 0).getbbox()
    if not solid:
        sys.exit("%s is transparent" % target)
    if solid[2] - solid[0] < 400:
        sys.exit("%s is only %d pixels wide; is the window on a Retina display?" % (target, solid[2] - solid[0]))
    body = image.crop(solid).convert("RGB")
body = body.resize((400, 400))
common = max(count for count, _ in body.getcolors(160000)) / 160000
if common > 0.985:
    sys.exit("%s looks blank (%.1f%% one colour)" % (target, common * 100))
# A new image has none of the capture's metadata, such as the time and the display profile.
if target.endswith(".jpg"):
    image = image.convert("RGB")
clean = Image.frombytes(image.mode, image.size, image.tobytes())
clean.save(target, optimize=True, quality=92, subsampling=0)
PY
}

run_xcodebuild() {
  local name="$1"; shift
  log "Building for $name (log: $DERIVED/build-$name.log)"
  if ! xcodebuild -project "$ROOT/Statement.xcodeproj" -scheme Statement -configuration Debug -derivedDataPath "$DERIVED" \
      -skipMacroValidation -skipPackagePluginValidation "$@" build >"$DERIVED/build-$name.log" 2>&1; then
    grep -E "error:" "$DERIVED/build-$name.log" >&2 || tail -40 "$DERIVED/build-$name.log" >&2
    die "Build failed; see $DERIVED/build-$name.log"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --state)
      [[ $# -ge 2 && " $(echo $STATES) " == *" $2:"* ]] || die "Unknown state '${2:-}' (try --help)"
      SELECTED+=("$2"); shift 2 ;;
    --skip-frames) FRAMES=0; shift ;;
    --no-build) BUILD=0; shift ;;
    -h | --help) usage; exit 0 ;;
    *) die "Unknown option '$1' (try --help)" ;;
  esac
done

python3 -c 'import PIL' 2>/dev/null || die "Pillow is required (python3 -m pip install --user Pillow)"
mkdir -p "$DERIVED/shots" "$OUT"

if [[ "$BUILD" -eq 1 ]]; then
  rm -rf "$MAC_APP"
  run_xcodebuild mac -destination "platform=macOS,arch=$(uname -m)" PRODUCT_BUNDLE_IDENTIFIER="$MAC_BUNDLE" \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= CODE_SIGN_ENTITLEMENTS=
fi
[[ -d "$MAC_APP" ]] || die "No app at $MAC_APP; run without --no-build"

cp "$ICON" "$DERIVED/shots/icon.png"
finish_png "$DERIVED/shots/icon.png" "$OUT/app-icon-1024.png" "" || die "Could not copy the app icon"

for appearance in $APPEARANCES; do
  CAPTURED=()
  for entry in $STATES; do
    state="${entry%%:*}" file="${entry#*:}"
    if [[ ${#SELECTED[@]} -gt 0 && " ${SELECTED[*]} " != *" $state "* ]]; then continue; fi
    log "$appearance: $state"
    target="$OUT/mac/$appearance/$file.png"
    capture_mac "$appearance" "$state" "$target" "$file"
    CAPTURED+=("$target")
  done
  [[ "$FRAMES" -eq 0 ]] || compose_mac "$appearance" "${CAPTURED[@]}"
done

log "Done. Images: $OUT"
