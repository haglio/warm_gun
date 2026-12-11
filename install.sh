#!/bin/zsh
# Xcode's build outlasts the iPhone's auto-lock, so the install waits until the phone is unlocked.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
exec > >(tee build/install.log) 2>&1
echo "This run is logged to $PWD/build/install.log."

source tools/require_overlay.sh
bundle=com.cmloegcmluin.warmgun.preview; (( production )) && bundle=com.cmloegcmluin.warmgun
upkeep=${HAGLIO_UPKEEP:-}
try_later() { echo "$1" >&2; exit 75; }

# devicectl's table lists simulators and prints a sentence when none match, so read its JSON instead.
if [[ -z "${DEVICE:-}" ]]; then
  DEVICE=$(xcrun devicectl list devices --quiet --json-output - \
    --filter "properties.hardware.platform == 'iOS' AND properties.hardware.reality != 'simulated'" 2>/dev/null \
    | python3 tools/phone.py device)
fi
if [[ -z "$DEVICE" ]]; then
  [[ -n "$upkeep" ]] && try_later "No iPhone found."
  echo "No iPhone found. Plug it in (unlock it), or pass DEVICE=<udid>." >&2
  exit 1
fi

locked() {
  xcrun devicectl device info lockState --device "$DEVICE" --quiet --json-output - 2>/dev/null | python3 tools/phone.py locked
}
running() {
  local app
  app=$(xcrun devicectl device info apps --device "$DEVICE" --bundle-id "$bundle" --quiet --json-output - 2>/dev/null \
    | python3 tools/phone.py installed-at)
  xcrun devicectl device info processes --device "$DEVICE" --quiet --json-output - 2>/dev/null \
    | python3 tools/phone.py running "$app"
}
if [[ -n "$upkeep" ]]; then
  if locked; then try_later "The iPhone is locked."; fi
  if running; then try_later "Warm Gun is open on the iPhone."; fi
fi

xcodebuild -project WarmGun.xcodeproj -scheme WarmGun \
  -destination "generic/platform=iOS" \
  -derivedDataPath build \
  -allowProvisioningUpdates build ASSETCATALOG_COMPILER_APPICON_NAME=$icon PRODUCT_BUNDLE_IDENTIFIER=$bundle

APP="build/Build/Products/Debug-iphoneos/Warm Gun.app"

if locked; then
  [[ -n "$upkeep" ]] && try_later "The iPhone locked during the build."
  echo "Unlock the iPhone to install. Waiting..." >&2
  while locked; do sleep 2; done
fi

# The phone sometimes drops the connection mid-install (CoreDeviceError 4000); a retry gets through.
for attempt in 1 2 3; do
  xcrun devicectl device install app --device "$DEVICE" "$APP" && break
  (( attempt < 3 )) || exit 1
  echo "Install attempt $attempt failed. Retrying in 5 seconds..." >&2
  sleep 5
done
echo "Installed onto $DEVICE."

preview_record="$(git rev-parse --git-common-dir)/warm-gun-preview"
remove_the_preview_once_all_it_was_built_from_has_shipped() {
  [[ -f "$preview_record" ]] && python3 tools/phone.py shipped "$(<"$preview_record")" || return 0
  xcrun devicectl device uninstall app --device "$DEVICE" com.cmloegcmluin.warmgun.preview && rm -f "$preview_record"
  echo "Removed the preview, whose changes have all shipped."
}
if (( production )); then
  remove_the_preview_once_all_it_was_built_from_has_shipped
else
  git rev-parse HEAD > "$preview_record"
fi
