import AppKit

MainActor.assumeIsolated {
    #if DEBUG
    if let output = ProcessInfo.processInfo.environment["COPYMANY_SCREENSHOTS"] {
        guard ProcessInfo.processInfo.environment["COPYMANY_DATA_DIR"] != nil else {
            fatalError("Set COPYMANY_DATA_DIR too, so the real history isn't touched")
        }
        DemoRenderer.run(output: URL(fileURLWithPath: output))
        exit(0)
    }
    #endif
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
