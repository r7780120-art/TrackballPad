import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBar = MenuBarController()
    private var retryTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UpdateManager.shared.cleanupLeftovers()
        ConfigManager.shared.load()
        ConfigManager.shared.beginWatching()
        EventInterceptor.shared.refreshExclusionState()
        ConfigManager.shared.onChange = { [weak self] _ in
            EventInterceptor.shared.refreshExclusionState()
            self?.menuBar.refresh()
            KeyBindingWindow.shared.configDidChange()
            ButtonInspectorWindow.shared.configDidChange()
        }
        menuBar.setup()

        // 首次运行时弹出辅助功能授权提示
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)

        if !EventInterceptor.shared.start() {
            // 还没授权时启动失败，授权后自动重试
            retryTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] t in
                if AXIsProcessTrusted(), EventInterceptor.shared.start() {
                    t.invalidate()
                    self?.retryTimer = nil
                    self?.menuBar.refresh()
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        EventInterceptor.shared.stop()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
