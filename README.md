# BrowserPicker for macOS

A tiny native macOS app that intercepts `http://` and `https://` links and lets you choose which browser (or app) should open them.

## Features

- **Native app bundle** (no Automator). Registers `http` and `https` URL schemes.
- **Picker dialog** on double-click, even without a URL.
- **Shows the requested URL** and the likely originating app in the dialog.
- **Logs every request** to `~/Library/Logs/BrowserPicker.log`.
- **Detects server-side redirects** with a short `curl` probe and shows them in the dialog.
- **Open in any app** via the "Other App..." option.
- **Exits cleanly** if you press Cancel.

## Files

| File | Purpose |
|------|---------|
| `BrowserPicker.swift` | Tiny Cocoa stub that receives URL open events and calls `picker.sh`. |
| `picker.sh` | Shell script that logs the request, checks redirects, and shows the native picker dialog. |
| `Info.plist` | App metadata and `CFBundleURLTypes` for `http`/`https`. |
| `build.sh` | Builds `/Applications/BrowserPicker.app` and prints registration commands. |

## Build

```bash
cd BrowserPicker
./build.sh
```

The script compiles the Swift stub, installs the bundle to `/Applications/BrowserPicker.app`, and ad-hoc signs it.

## Register and set as default

```bash
# Register with Launch Services
/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f /Applications/BrowserPicker.app

# Set as default with duti (install first: brew install duti)
duti -s com.pacher.browserpicker http
duti -s com.pacher.browserpicker https
```

If you don't have `duti`, the build script prints a small Swift helper that calls `LSSetDefaultHandlerForURLScheme`.

## Logs

All intercepted requests and the choices you make are appended to:

```
~/Library/Logs/BrowserPicker.log
```

Example:

```
[2026-06-29 15:32:40] REQUEST url="https://example.com" source_name="Safari" source_bundle="com.apple.Safari"
[2026-06-29 15:32:42] OPENED browser="Firefox" url="https://example.com" source_name="Safari"
```
