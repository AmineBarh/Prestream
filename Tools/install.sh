#!/bin/zsh
# Builds Prestream, signs it with the local "Prestream Local Signing"
# certificate and installs it in /Applications.
#
# A fixed certificate keeps the app's identity the same from one build to the
# next, so macOS remembers the microphone, speech recognition, call audio and
# camera permissions instead of asking again after every update.
set -euo pipefail

cd "${0:A:h}/.."
BUILD="${TMPDIR:-/tmp}/prestream-build"
IDENTITY="Prestream Local Signing"

xcodebuild -project Prestream.xcodeproj -scheme Prestream -configuration Release \
  -destination 'platform=macOS' -derivedDataPath "$BUILD" \
  CODE_SIGN_IDENTITY="-" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="" build | grep -E "error:|BUILD" || true

APP="$BUILD/Build/Products/Release/Prestream.app"
[[ -d "$APP" ]] || { echo "Build failed"; exit 1; }

if security find-identity -p codesigning | grep -q "\"$IDENTITY\""; then
  codesign --force --sign "$IDENTITY" --options runtime \
    --preserve-metadata=entitlements "$APP"
else
  echo "No \"$IDENTITY\" certificate: macOS will ask for permissions again."
fi

osascript -e 'tell application id "dev.prestream.app" to quit' 2>/dev/null || true
sleep 1
rm -rf /Applications/Prestream.app
ditto "$APP" /Applications/Prestream.app
open /Applications/Prestream.app
echo "Installed /Applications/Prestream.app"
