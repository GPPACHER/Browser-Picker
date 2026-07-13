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

# Hardened-runtime entitlements are required for the app to appear in the
# System Settings default-browser list on macOS 15+.
ENTITLEMENTS_PATH="${APP_PATH}/Contents/Resources/BrowserPicker.entitlements"
cat > "${ENTITLEMENTS_PATH}" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.automation.apple-events</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc sign the bundle with hardened runtime so Gatekeeper and the default
# browser picker allow it.
codesign --force --deep --sign - --entitlements "${ENTITLEMENTS_PATH}" --options runtime "${APP_PATH}"

echo "==> Build complete."
echo ""
echo "Register with Launch Services:"
echo "  /System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f ${APP_PATH}"
echo ""
echo "On macOS 15+ set BrowserPicker as the default browser via System Settings:"
echo "  System Settings > General > Default web browser > BrowserPicker"
echo ""
echo "On older macOS you can also use duti (install first: brew install duti):"
echo "  duti -s ${BUNDLE_ID} http"
echo "  duti -s ${BUNDLE_ID} https"
