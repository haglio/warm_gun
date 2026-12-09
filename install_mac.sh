#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
source tools/require_overlay.sh
production=0; [[ -d .git ]] && production=1
icon=AppIconPreview; (( production )) && icon=AppIcon
APP="$PWD/build/Build/Products/Release/Warm Gun.app"
PREVIEWS="$PWD/build/preview"

if (( production )); then
  DEST=$(sed -n 's/^mac-app = { path = "\([^"]*\)".*/\1/p' pyproject.toml)
  DEST=${DEST/#\~/$HOME}
  [[ -n "$DEST" ]] || { echo "pyproject.toml names no mac-app path" >&2; exit 1; }
  running_from="$DEST"
  naming=()
else
  source tools/family_python.sh
  shown=$("$python" -m shared_ui.preview "Warm Gun" "$PWD")
  DEST="$PREVIEWS/${shown//\//:}.app"
  running_from="$PREVIEWS/.*"
  naming=(APP_NAME_SHOWN="$shown")
fi
# With a copy still running, macOS's `open` would only bring the old build to the front.
pkill -f "$running_from/Contents/MacOS/Warm Gun" 2>/dev/null || true

# xcodebuild's `generic/platform=macOS` names the native Mac build; a bare `platform=macOS` can
# also match the "Designed for iPhone" variant.
xcodebuild -project WarmGun.xcodeproj -scheme WarmGun \
  -destination "generic/platform=macOS" \
  -configuration Release \
  -derivedDataPath build build ASSETCATALOG_COMPILER_APPICON_NAME=$icon "${naming[@]}"

rm -rf "$DEST" "$PREVIEWS"
mkdir -p "$(dirname "$DEST")"
ditto "$APP" "$DEST"
if (( production )); then echo "Installed $DEST"; else echo "Built the preview at $DEST"; fi
new_instance_even_beside_production=-n
if [[ "${OPEN:-1}" != 0 && -z "${HAGLIO_UPKEEP:-}" ]]; then open $new_instance_even_beside_production "$DEST"; fi
