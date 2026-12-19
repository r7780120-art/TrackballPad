import AppKit
import ApplicationServices

/// 菜单栏界面（中文）
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    private let toggleItem = NSMenuItem(title: "启用手势", action: nil, keyEquivalent: "")
    private var presetItems: [PresetID: NSMenuItem] = [:]
    private var engineItems: [GestureEngineMode: NSMenuItem] = [:]
    private let permissionItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let presetInfoItem = NSMenuItem(title: "查看当前方案说明", action: nil, keyEquivalent: "")

    private var gesturesEnabled = true
    private var permissionTimer: Timer?

    func setup() {
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "circle.circle", accessibilityDescription: "TrackballPad")
            if button.image == nil { button.title = "TP" }
        }
        menu.delegate = self

        toggleItem.target = self
        toggleItem.action = #selector(toggleEnabled)
        menu.addItem(toggleItem)
        menu.addItem(.separator())

        let presetMenu = NSMenu()
        for p in PresetLibrary.builtIn {
            let item = NSMenuItem(title: p.chineseName, action: #selector(selectPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = p.rawValue
            presetMenu.addItem(item)
            presetItems[p] = item
        }
        presetMenu.addItem(.separator())
        let custom = NSMenuItem(title: PresetID.custom.chineseName, action: nil, keyEquivalent: "")
        presetMenu.addItem(custom)
        presetItems[.custom] = custom
        let presetRoot = NSMenuItem(title: "预设方案", action: nil, keyEquivalent: "")
        presetRoot.submenu = presetMenu
        menu.addItem(presetRoot)

        presetInfoItem.target = self
        presetInfoItem.action = #selector(showPresetInfo)
        menu.addItem(presetInfoItem)

        let engineMenu = NSMenu()
        for m in GestureEngineMode.allCases {
            let item = NSMenuItem(title: m.chineseName, action: #selector(selectEngine(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = m.rawValue
            engineMenu.addItem(item)
            engineItems[m] = item
        }
        let engineRoot = NSMenuItem(title: "手势模式", action: nil, keyEquivalent: "")
        engineRoot.submenu = engineMenu
        menu.addItem(engineRoot)

        menu.addItem(.separator())
        add("打开「按键编号侦测」窗口", #selector(openInspector))
        add("打开配置文件 (config.json)", #selector(openConfig))
        add("重新加载配置", #selector(reloadConfig))

        menu.addItem(.separator())
        permissionItem.target = self
        permissionItem.action = #selector(openAccessibilitySettings)
        menu.addItem(permissionItem)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 TrackballPad", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        refresh()
    }

    private func add(_ title: String, _ sel: Selector) {
        let item = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
    }

    func menuWillOpen(_ menu: NSMenu) { refresh() }

    func refresh() {
        let c = ConfigManager.shared.config
        toggleItem.title = gesturesEnabled ? "暂停手势" : "启用手势"
        toggleItem.state = gesturesEnabled ? .on : .off
        for (p, item) in presetItems { item.state = (p == c.activePreset) ? .on : .off }
        for (m, item) in engineItems { item.state = (m == c.gestureEngine) ? .on : .off }
        let trusted = AXIsProcessTrusted()
        let running = EventInterceptor.shared.isRunning
        if trusted && running {
            permissionItem.title = "辅助功能权限：已授权 ✓"
        } else if trusted {
            permissionItem.title = "辅助功能权限：已授权，但拦截未启动（点此重新检查）"
        } else {
            permissionItem.title = "辅助功能权限：未授权 — 点此打开系统设置"
        }
        statusItem.button?.appearsDisabled = !gesturesEnabled
    }

    // MARK: 动作

    @objc private func toggleEnabled() {
        gesturesEnabled.toggle()
        EventInterceptor.shared.enabled = gesturesEnabled
        refresh()
    }

    @objc private func selectPreset(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let p = PresetID(rawValue: raw) else { return }
        ConfigManager.shared.switchPreset(p)
        refresh()
    }

    @objc private func selectEngine(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let m = GestureEngineMode(rawValue: raw) else { return }
        ConfigManager.shared.setEngine(m)
        refresh()
    }

    @objc private func showPresetInfo() {
        let p = ConfigManager.shared.config.activePreset
        let alert = NSAlert()
        alert.messageText = p.chineseName
        var text = PresetLibrary.summary(for: p)
        text += "\n\n按键编号以 macOS 收到的为准：1 = 左键，2 = 右键，3 = 第 3 键，4 = 第 4 键。"
        text += "\n如果左上 / 右上对应的编号不同，请用「按键编号侦测」确认后，在 config.json 里调整 buttonNumber。"
        alert.informativeText = text
        alert.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func openInspector() { ButtonInspectorWindow.shared.show() }
    @objc private func openConfig() { ConfigManager.shared.openInEditor() }
    @objc private func reloadConfig() { ConfigManager.shared.reload(); refresh() }

    @objc private func openAccessibilitySettings() {
        if !EventInterceptor.shared.isRunning { _ = EventInterceptor.shared.start() }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        refresh()
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
