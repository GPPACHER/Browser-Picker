import Cocoa

/// Minimal native app bundle stub for BrowserPicker.
/// Receives URL open events from Launch Services, determines the likely
/// originating application, and delegates to picker.sh to show the dialog.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var handled = false
    private var fallbackTask: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Register for GURL Apple Events as a fallback.
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(event:replyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )

        // If no URL open event arrives within a few seconds, treat this as a
        // plain double-click and show the picker with no URL.
        fallbackTask = DispatchWorkItem { [weak self] in
            guard let self = self, !self.handled else { return }
            self.handled = true
            self.runPicker(url: "", sourceName: "double-click", sourceBundleID: "double-click")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: fallbackTask!)
    }

    @objc func handleGetURL(event: NSAppleEventDescriptor, replyEvent: NSAppleEventDescriptor) {
        handled = true
        fallbackTask?.cancel()

        let url = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue ?? ""
        let source = sourceFromAppleEvent(event)
        runPicker(url: url, sourceName: source.name, sourceBundleID: source.bundleID)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        handled = true
        fallbackTask?.cancel()

        let source = currentSourceApp()
        if let url = urls.first {
            runPicker(url: url.absoluteString, sourceName: source.name, sourceBundleID: source.bundleID)
        } else {
            runPicker(url: "", sourceName: "double-click", sourceBundleID: "double-click")
        }
    }

    private func runPicker(url: String, sourceName: String, sourceBundleID: String) {
        guard let scriptPath = Bundle.main.path(forResource: "picker", ofType: "sh") else {
            fputs("BrowserPicker: picker.sh not found in bundle\n", stderr)
            NSApp.terminate(nil)
            return
        }

        let task = Process()
        task.launchPath = "/bin/bash"
        task.arguments = [scriptPath, url, sourceName, sourceBundleID]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            task.waitUntilExit()
        } catch {
            fputs("BrowserPicker: failed to run picker.sh: \(error)\n", stderr)
        }

        NSApp.terminate(nil)
    }
}

func sourceFromAppleEvent(_ event: NSAppleEventDescriptor) -> (name: String, bundleID: String) {
    if let pidAttr = event.attributeDescriptor(forKeyword: keySenderPIDAttr) {
        return sourceInfo(pid: pid_t(pidAttr.int32Value))
    }
    return ("unknown", "unknown")
}

/// Returns the most likely source application for a URL open.
/// BrowserPicker becomes frontmost when launched, so we use the previously
/// frontmost visible application as a heuristic.
func currentSourceApp() -> (name: String, bundleID: String) {
    let script = """
        tell application "System Events"
            set procs to every application process whose visible is true
            if (count of procs) < 2 then
                return "unknown|unknown"
            end if
            set prevProc to item -2 of procs
            set prevName to name of prevProc
            set prevBundleID to bundle identifier of prevProc
            return prevName & "|" & prevBundleID
        end tell
        """

    let task = Process()
    task.launchPath = "/usr/bin/osascript"
    task.arguments = ["-e", script]
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice

    do {
        try task.run()
        task.waitUntilExit()
        let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown|unknown"
        let parts = output.split(separator: "|", maxSplits: 1).map(String.init)
        if parts.count == 2 {
            return (parts[0], parts[1])
        }
    } catch {
        // ignore
    }

    return ("unknown", "unknown")
}

func sourceInfo(pid: pid_t) -> (name: String, bundleID: String) {
    var name = "unknown"
    var bundleID = "unknown"

    let process = Process()
    process.launchPath = "/bin/ps"
    process.arguments = ["-p", "\(pid)", "-o", "comm="]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    do {
        try process.run()
        process.waitUntilExit()
        if let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), !output.isEmpty {
            name = (output as NSString).lastPathComponent
        }
    } catch {
        // ignore
    }

    if let runningApp = NSRunningApplication(processIdentifier: pid) {
        bundleID = runningApp.bundleIdentifier ?? bundleID
    }

    return (name, bundleID)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
