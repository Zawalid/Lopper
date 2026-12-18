#!/usr/bin/env bash
# Builds Lopper.app into build/. Ad hoc signed unless SIGN_IDENTITY is set (a "Developer ID Application: ..." name).
# The marketing version comes from App/project.yml; the build number is the number of commits, so every build of a
# different commit is distinguishable and the number only ever goes up.
# A Developer ID build gets the hardened runtime and a secure timestamp on every piece of code, which notarization needs.
# usage: scripts/build-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${SIGN_IDENTITY:--}"
BUILD_NUMBER="$(git rev-list --count HEAD)"
DEVELOPER_ID=NO
EXTRA=()
# Notarization needs the hardened runtime; force it on for Developer ID even if project.yml leaves it off.
[[ "$IDENTITY" == "Developer ID Application:"* ]] && { DEVELOPER_ID=YES; EXTRA=(ENABLE_HARDENED_RUNTIME=YES); }
(cd App && xcodegen generate)
rm -rf build/Lopper.xcarchive build/Lopper.app
xcodebuild archive \
  -project App/Lopper.xcodeproj -scheme Lopper -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath build/Lopper.xcarchive \
  CODE_SIGN_IDENTITY="$IDENTITY" CODE_SIGN_STYLE=Manual \
  ${EXTRA[@]+"${EXTRA[@]}"} \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  OTHER_CODE_SIGN_FLAGS="--timestamp" | tail -3
cp -R build/Lopper.xcarchive/Products/Applications/Lopper.app build/Lopper.app

if [[ "$DEVELOPER_ID" == YES ]]; then
  # Xcode signs Sparkle.framework but not the helpers inside it, which keep Sparkle's own signature and fail notarization.
  # Re-sign them from the inside out, then the app with the entitlements Xcode gave it. Drop this block if there is no Sparkle.
  SPARKLE=build/Lopper.app/Contents/Frameworks/Sparkle.framework
  sign() { codesign --force --sign "$IDENTITY" --options runtime --timestamp "$@"; }
  sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
  sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
  sign "$SPARKLE/Versions/B/Autoupdate"
  sign "$SPARKLE/Versions/B/Updater.app"
  sign "$SPARKLE"
  sign --preserve-metadata=entitlements build/Lopper.app
fi
codesign --verify --deep --strict build/Lopper.app
VERSION="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/Lopper.app/Contents/Info.plist)"
echo "built build/Lopper.app: version $VERSION, build $BUILD_NUMBER (identity: $IDENTITY)"
