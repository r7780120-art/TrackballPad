import AppKit
import ApplicationServices

/// 菜单栏界面（中文）
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    private let toggleItem = NSMenuItem(title: "启用手势", action: nil, keyEquivalent: "")
    private let excludeAppItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var currentExternalBundleId: String?
    private var presetItems: [PresetID: NSMenuItem] = [:]
    private var engineItems: [GestureEngineMode: NSMenuItem] = [:]
    private let permissionItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let presetInfoItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let presetRoot = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let engineRoot = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let bindingsItem = NSMenuItem(title: "", action: nil, keyEquivalent: ",")
    private let inspectorItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let reloadItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let languageRoot = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var languageItems: [AppLanguage: NSMenuItem] = [:]
    private let checkUpdateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "", action: nil, keyEquivalent: "q")

    private var gesturesEnabled = true
    private var permissionTimer: Timer?

    func setup() {
        EventInterceptor.shared.onToggleEnabled = { [weak self] on in
            self?.gesturesEnabled = on
            self?.refresh()
        }
        EventInterceptor.shared.onFrontmostAppChanged = { [weak self] in
            self?.refresh()
        }
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "circle.circle", accessibilityDescription: "TrackballPad")
            if button.image == nil { button.title = "TP" }
        }
        menu.delegate = self

        permissionItem.target = self
        permissionItem.action = #selector(openAccessibilitySettings)
        menu.addItem(permissionItem)
        menu.addItem(.separator())

        toggleItem.target = self
        toggleItem.action = #selector(toggleEnabled)
        toggleItem.keyEquivalent = "="
        toggleItem.keyEquivalentModifierMask = [.command, .control]
        menu.addItem(toggleItem)

        excludeAppItem.target = self
        excludeAppItem.action = #selector(toggleExcludeCurrentApp)
        excludeAppItem.keyEquivalent = "\u{08}"
        excludeAppItem.keyEquivalentModifierMask = [.command, .control]
        menu.addItem(excludeAppItem)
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
        engineRoot.submenu = engineMenu
        menu.addItem(engineRoot)

        menu.addItem(.separator())
        bindingsItem.action = #selector(openKeyBindings)
        bindingsItem.target = self
        menu.addItem(bindingsItem)
        for (item, sel) in [(inspectorItem, #selector(openInspector)), (reloadItem, #selector(reloadConfig))] {
            item.action = sel
            item.target = self
            menu.addItem(item)
        }

        // 语言：放在「重新加载配置」下面，右侧展开
        let languageMenu = NSMenu()
        let languageChoices: [(AppLanguage, String)] = [(.system, ""), (.zh, "中文"), (.en, "English")]
        for (lang, fixedTitle) in languageChoices {
            let item = NSMenuItem(title: fixedTitle, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = lang.rawValue
            languageMenu.addItem(item)
            languageItems[lang] = item
        }
        languageRoot.submenu = languageMenu
        menu.addItem(languageRoot)

        menu.addItem(.separator())
        checkUpdateItem.target = self
        checkUpdateItem.action = #selector(checkForUpdates)
        menu.addItem(checkUpdateItem)
        quitItem.action = #selector(quit)
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        refresh()
    }


    func menuWillOpen(_ menu: NSMenu) { refresh() }

    func refresh() {
        let c = ConfigManager.shared.config
        toggleItem.title = gesturesEnabled ? L("暂停手势", "Pause Gestures") : L("启用手势", "Enable Gestures")
        let frontApp = NSWorkspace.shared.frontmostApplication
        if let bundleId = frontApp?.bundleIdentifier, !bundleId.isEmpty, bundleId != Bundle.main.bundleIdentifier {
            currentExternalBundleId = bundleId
            let name = frontApp?.localizedName ?? bundleId
            let excluded = c.isAppExcluded(bundleId)
            excludeAppItem.isHidden = false
            excludeAppItem.state = excluded ? .on : .off
            excludeAppItem.title = excluded
                ? L("已排除当前应用：\(name)", "Excluded Current App: \(name)")
                : L("排除当前应用：\(name)", "Exclude Current App: \(name)")
        } else {
            currentExternalBundleId = nil
            excludeAppItem.isHidden = true
        }
        presetRoot.title = L("预设方案", "Presets")
        for (p, item) in presetItems { item.title = p.displayName }
        presetInfoItem.title = L("查看当前方案说明", "Show Current Preset Details")
        engineRoot.title = L("手势模式", "Gesture Mode")
        for (m, item) in engineItems { item.title = m.displayName }
        bindingsItem.title = L("按键绑定与设置…", "Key Binding & Settings…")
        inspectorItem.title = L("打开「按键编号侦测」窗口", "Open Button Number Inspector")
        reloadItem.title = L("重新加载配置", "Reload Config")
        languageRoot.title = L("语言", "Language")
        languageItems[.system]?.title = L("跟随系统", "Follow System")
        for (lang, item) in languageItems { item.state = (lang == c.language) ? .on : .off }
        let appVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
        let verSuffix = appVersion.isEmpty ? "" : " (v\(appVersion))"
        checkUpdateItem.title = L("检查更新…\(verSuffix)", "Check for Updates…\(verSuffix)")
        quitItem.title = L("退出 TrackballPad", "Quit TrackballPad")
        toggleItem.state = gesturesEnabled ? .on : .off
        for (p, item) in presetItems { item.state = (p == c.activePreset) ? .on : .off }
        for (m, item) in engineItems { item.state = (m == c.gestureEngine) ? .on : .off }
        let trusted = AXIsProcessTrusted()
        let running = EventInterceptor.shared.isRunning
        if trusted && running {
            permissionItem.title = L("辅助功能权限：已授权 ✓", "Accessibility: Granted ✓")
        } else if trusted {
            permissionItem.title = L("辅助功能权限：已授权，但拦截未启动（点此重新检查）", "Accessibility: Granted, but interception isn't running (click to recheck)")
        } else {
            permissionItem.title = L("辅助功能权限：未授权 — 点此打开系统设置", "Accessibility: Not Granted — Click to Open System Settings")
        }
        statusItem.button?.appearsDisabled = !gesturesEnabled || EventInterceptor.shared.isCurrentAppExcluded
    }

    // MARK: 动作

    @objc private func toggleEnabled() {
        // 与快捷键 ⌃⌘= 走同一条路径，保证菜单勾选和状态栏图标同步
        EventInterceptor.shared.toggleEnabled()
    }

    @objc private func toggleExcludeCurrentApp() {
        guard let bundleId = currentExternalBundleId else { return }
        ConfigManager.shared.toggleExcluded(bundleId)
        refresh()
    }

    @objc private func selectPreset(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let p = PresetID(rawValue: raw) else { return }
        ConfigManager.shared.switchPreset(p)
        refresh()
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let lang = AppLanguage(rawValue: raw) else { return }
        ConfigManager.shared.update { $0.language = lang }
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
        alert.messageText = p.displayName
        var text = PresetLibrary.localizedSummary(for: p)
        text += L("\n\n按键编号以 macOS 收到的为准：1 = 左键，2 = 右键，3 = 第 3 键，4 = 第 4 键。",
                  "\n\nButton numbers are the ones macOS receives: 1 = left click, 2 = right click, 3 = button 3, 4 = button 4.")
        text += L("\n如果左上 / 右上对应的编号不同，可以用「按键绑定与设置」窗口录制按键并调整编号。",
                  "\nIf your top-left / top-right buttons report different numbers, record them in the Key Binding & Settings window and adjust the numbers there.")
        alert.informativeText = text
        alert.addButton(withTitle: L("好", "OK"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func openKeyBindings() { KeyBindingWindow.shared.show() }
    @objc private func openInspector() { ButtonInspectorWindow.shared.show() }
    @objc private func reloadConfig() { ConfigManager.shared.reload(); refresh() }

    @objc private func openAccessibilitySettings() {
        if !EventInterceptor.shared.isRunning { _ = EventInterceptor.shared.start() }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        refresh()
    }

    @objc private func checkForUpdates() { UpdateManager.shared.checkForUpdatesManually() }
    @objc private func quit() { NSApp.terminate(nil) }
}
