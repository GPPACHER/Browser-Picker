#!/bin/bash
set -euo pipefail

# Build BrowserPicker.app from the source files in this directory.
# The resulting app is installed to /Applications/BrowserPicker.app.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_PATH="/Applications/BrowserPicker.app"
BUNDLE_ID="com.pacher.browserpicker"

echo "==> Building BrowserPicker at ${APP_PATH}"

# Back up any existing app once.
if [ -e "${APP_PATH}" ] && [ ! -e "${APP_PATH}.backup" ]; then
    echo "==> Backing up existing app to ${APP_PATH}.backup"
    mv "${APP_PATH}" "${APP_PATH}.backup"
fi

# Create bundle structure.
mkdir -p "${APP_PATH}/Contents/MacOS"
mkdir -p "${APP_PATH}/Contents/Resources"

# Copy Info.plist and resources.
cp "${SCRIPT_DIR}/Info.plist" "${APP_PATH}/Contents/Info.plist"
cp "${SCRIPT_DIR}/picker.sh" "${APP_PATH}/Contents/Resources/picker.sh"
chmod +x "${APP_PATH}/Contents/Resources/picker.sh"

# Compile the Swift stub.
swiftc -O -o "${APP_PATH}/Contents/MacOS/BrowserPicker" "${SCRIPT_DIR}/BrowserPicker.swift"
chmod +x "${APP_PATH}/Contents/MacOS/BrowserPicker"

# Ad-hoc sign the bundle so Gatekeeper allows it to run.
codesign --force --deep --sign - "${APP_PATH}"

echo "==> Build complete."
echo ""
echo "Register with Launch Services:"
echo "  /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f ${APP_PATH}"
echo ""
echo "Set as default browser with duti (install first: brew install duti):"
echo "  duti -s ${BUNDLE_ID} http"
echo "  duti -s ${BUNDLE_ID} https"
echo ""
echo "Or set as default without duti:"
echo "  swiftc -o /tmp/set_default_browser - <<'EOF'"
echo "  import Foundation"
echo "  import CoreServices"
echo "  let bundleID = \"${BUNDLE_ID}\" as CFString"
echo "  for scheme in [\"http\", \"https\"] {"
echo "      LSSetDefaultHandlerForURLScheme(scheme as CFString, bundleID)"
echo "  }"
echo "  EOF"
echo "  /tmp/set_default_browser"
