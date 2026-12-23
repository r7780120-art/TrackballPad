import AppKit
import ApplicationServices
import UniformTypeIdentifiers

// MARK: - 触发方式（对应 ButtonMapping 的 8 个动作字段）

private enum Trigger: Int, CaseIterable {
    case shortPress, doubleTap, dragUp, dragDown, dragLeft, dragRight, dragUpLeft, dragUpRight, dragDownLeft, dragDownRight, holdScrollUp, holdScrollDown

    var title: String {
        switch self {
        case .shortPress: return L("短按（轻点）", "Short Press (Tap)")
        case .doubleTap: return L("快速双击", "Double Tap")
        case .dragUp: return L("按住 + 向上滚球", "Hold + Roll Up")
        case .dragDown: return L("按住 + 向下滚球", "Hold + Roll Down")
        case .dragLeft: return L("按住 + 向左滚球", "Hold + Roll Left")
        case .dragRight: return L("按住 + 向右滚球", "Hold + Roll Right")
        case .dragUpLeft: return L("按住 + 向左上滚球", "Hold + Roll Up-Left")
        case .dragUpRight: return L("按住 + 向右上滚球", "Hold + Roll Up-Right")
        case .dragDownLeft: return L("按住 + 向左下滚球", "Hold + Roll Down-Left")
        case .dragDownRight: return L("按住 + 向右下滚球", "Hold + Roll Down-Right")
        case .holdScrollUp: return L("按住 + 向上滚动 / 扭球", "Hold + Scroll Up / Twist")
        case .holdScrollDown: return L("按住 + 向下滚动 / 扭球", "Hold + Scroll Down / Twist")
        }
    }

    var slotKey: String {
        switch self {
        case .shortPress: return "shortPress"
        case .doubleTap: return "doubleTap"
        case .dragUp: return "dragUp"
        case .dragDown: return "dragDown"
        case .dragLeft: return "dragLeft"
        case .dragRight: return "dragRight"
        case .dragUpLeft: return "dragUpLeft"
        case .dragUpRight: return "dragUpRight"
        case .dragDownLeft: return "dragDownLeft"
        case .dragDownRight: return "dragDownRight"
        case .holdScrollUp: return "holdScrollUp"
        case .holdScrollDown: return "holdScrollDown"
        }
    }

    var symbol: String {
        switch self {
        case .shortPress: return "hand.tap"
        case .doubleTap: return "hand.tap.fill"
        case .dragUp: return "arrow.up"
        case .dragDown: return "arrow.down"
        case .dragLeft: return "arrow.left"
        case .dragRight: return "arrow.right"
        case .dragUpLeft: return "arrow.up.left"
        case .dragUpRight: return "arrow.up.right"
        case .dragDownLeft: return "arrow.down.left"
        case .dragDownRight: return "arrow.down.right"
        case .holdScrollUp: return "arrow.up.circle"
        case .holdScrollDown: return "arrow.down.circle"
        }
    }

    func get(_ m: ButtonMapping) -> GestureAction {
        switch self {
        case .shortPress: return m.shortPressAction
        case .doubleTap: return m.doubleTapAction
        case .dragUp: return m.dragUp
        case .dragDown: return m.dragDown
        case .dragLeft: return m.dragLeft
        case .dragRight: return m.dragRight
        case .dragUpLeft: return m.dragUpLeft
        case .dragUpRight: return m.dragUpRight
        case .dragDownLeft: return m.dragDownLeft
        case .dragDownRight: return m.dragDownRight
        case .holdScrollUp: return m.holdScrollUp
        case .holdScrollDown: return m.holdScrollDown
        }
    }

    func set(_ m: inout ButtonMapping, _ a: GestureAction) {
        switch self {
        case .shortPress: m.shortPressAction = a
        case .doubleTap: m.doubleTapAction = a
        case .dragUp: m.dragUp = a
        case .dragDown: m.dragDown = a
        case .dragLeft: m.dragLeft = a
        case .dragRight: m.dragRight = a
        case .dragUpLeft: m.dragUpLeft = a
        case .dragUpRight: m.dragUpRight = a
        case .dragDownLeft: m.dragDownLeft = a
        case .dragDownRight: m.dragDownRight = a
        case .holdScrollUp: m.holdScrollUp = a
        case .holdScrollDown: m.holdScrollDown = a
        }
    }
}

// MARK: - 小控件工厂

private func label(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
    let l = NSTextField(labelWithString: text)
    l.font = .systemFont(ofSize: size, weight: weight)
    l.textColor = color
    return l
}

private func hstack(_ views: [NSView], spacing: CGFloat = 8) -> NSStackView {
    let s = NSStackView(views: views)
    s.orientation = .horizontal
    s.alignment = .centerY
    s.spacing = spacing
    return s
}

private func vstack(_ views: [NSView], spacing: CGFloat = 8, alignment: NSLayoutConstraint.Attribute = .leading) -> NSStackView {
    let s = NSStackView(views: views)
    s.orientation = .vertical
    s.alignment = alignment
    s.spacing = spacing
    return s
}

private func spacer() -> NSView {
    let v = NSView()
    v.setContentHuggingPriority(.init(1), for: .horizontal)
    return v
}

/// 圆角徽章「键 N」或组合键「1+2」「1+2+4」
private final class BadgeView: NSView {
    private let text = NSTextField(labelWithString: "")
    private var widthConstraint: NSLayoutConstraint!
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
        text.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        text.textColor = .controlAccentColor
        text.alignment = .center
        text.translatesAutoresizingMaskIntoConstraints = false
        addSubview(text)
        translatesAutoresizingMaskIntoConstraints = false
        widthConstraint = widthAnchor.constraint(greaterThanOrEqualToConstant: 42)
        NSLayoutConstraint.activate([
            widthConstraint,
            heightAnchor.constraint(equalToConstant: 24),
            text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            text.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            text.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ m: ButtonMapping) {
        if m.isChord {
            text.stringValue = m.comboDescription
            widthConstraint.constant = CGFloat(max(44, m.comboDescription.count * 8 + 14))
        } else {
            text.stringValue = L("键 \(m.buttonNumber)", "Btn \(m.buttonNumber)")
            widthConstraint.constant = 42
        }
    }
    override func updateLayer() {
        layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
    }
    override var wantsUpdateLayer: Bool { true }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// 下拉菜单中的单个应用行（带右侧垃圾桶删除图标）
private final class AppProfileMenuItemView: NSView {
    private let bg = NSView()
    private let check = NSImageView()
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let deleteButton = NSButton()
    private let onSelect: () -> Void
    private let onDelete: (() -> Void)?
    private var trackingArea: NSTrackingArea?

    init(title: String, icon: NSImage?, selected: Bool, deletable: Bool, isAddRow: Bool = false,
         onSelect: @escaping () -> Void, onDelete: (() -> Void)? = nil) {
        self.onSelect = onSelect
        self.onDelete = onDelete
        super.init(frame: NSRect(x: 0, y: 0, width: 220, height: 30))
        autoresizingMask = [.width]

        bg.wantsLayer = true
        bg.layer?.cornerRadius = 5
        bg.layer?.backgroundColor = NSColor.clear.cgColor
        bg.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bg)

        check.translatesAutoresizingMaskIntoConstraints = false
        if selected, let img = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil) {
            check.image = img
            check.contentTintColor = .controlAccentColor
        }
        addSubview(check)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        if isAddRow, let img = NSImage(systemSymbolName: "plus.circle", accessibilityDescription: nil) {
            iconView.image = img
            iconView.contentTintColor = .labelColor
        } else {
            iconView.image = icon
        }
        addSubview(iconView)

        titleLabel.stringValue = title
        titleLabel.font = .systemFont(ofSize: 13, weight: selected ? .semibold : .regular)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        deleteButton.isBordered = false
        deleteButton.bezelStyle = .inline
        deleteButton.image = NSImage(systemSymbolName: "trash", accessibilityDescription: "Delete")
        deleteButton.contentTintColor = .secondaryLabelColor
        deleteButton.target = self
        deleteButton.action = #selector(deleteClicked)
        deleteButton.isHidden = !deletable
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(deleteButton)

        NSLayoutConstraint.activate([
            bg.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            bg.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            bg.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            bg.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            check.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            check.centerYAnchor.constraint(equalTo: centerYAnchor),
            check.widthAnchor.constraint(equalToConstant: 12),
            check.heightAnchor.constraint(equalToConstant: 12),

            iconView.leadingAnchor.constraint(equalTo: check.trailingAnchor, constant: 6),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: icon == nil && !isAddRow ? 0 : 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: (icon == nil && !isAddRow) ? 0 : 6),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: deleteButton.leadingAnchor, constant: -6),

            deleteButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            deleteButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            deleteButton.widthAnchor.constraint(equalToConstant: 20),
            deleteButton.heightAnchor.constraint(equalToConstant: 20),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let ta = trackingArea { removeTrackingArea(ta) }
        let ta = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: nil)
        addTrackingArea(ta)
        trackingArea = ta
    }

    override func mouseEntered(with event: NSEvent) {
        bg.layer?.backgroundColor = NSColor.selectedContentBackgroundColor.withAlphaComponent(0.18).cgColor
    }

    override func mouseExited(with event: NSEvent) {
        bg.layer?.backgroundColor = NSColor.clear.cgColor
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if !deleteButton.isHidden, deleteButton.frame.insetBy(dx: -4, dy: -4).contains(pt) {
            return
        }
        enclosingMenuItem?.menu?.cancelTracking()
        onSelect()
    }

    @objc private func deleteClicked() {
        enclosingMenuItem?.menu?.cancelTracking()
        onDelete?()
    }
}

// MARK: - 「按键绑定与设置」窗口

/// 通用的可视化按键绑定与设置窗口：录制任意按键编号、用下拉菜单绑定手势、调节灵敏度。
/// 所有修改先写入窗口草稿 draftConfig，必须点击「保存」按钮才会正式写入 config.json 并生效；放弃或关闭未保存时自动恢复。
final class KeyBindingWindow: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    static let shared = KeyBindingWindow()

    private var window: NSWindow?
    private var built = false
    /// 需要随语言切换更新文字的静态控件：(控件, 中文, 英文)
    private var localizedLabels: [(NSTextField, String, String)] = []
    private var localizedButtons: [(NSButton, String, String)] = []
    private var triggerLabels: [Trigger: NSTextField] = [:]
    private var sliderLabels: [String: (NSTextField, String, String, NSTextField, String, String)] = [:]

    private func loc(_ zh: String, _ en: String, size: CGFloat = 13, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let l = label(L(zh, en), size: size, weight: weight, color: color)
        localizedLabels.append((l, zh, en))
        return l
    }

    private func locButton(_ b: NSButton, _ zh: String, _ en: String) -> NSButton {
        b.title = L(zh, en)
        localizedButtons.append((b, zh, en))
        return b
    }

    /// 语言切换后更新所有静态文字
    private func applyLanguage() {
        let appVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
        let verSuffix = appVersion.isEmpty ? "" : " (v\(appVersion))"
        window?.title = L("TrackballPad · 按键绑定与设置\(verSuffix)", "TrackballPad · Key Binding & Settings\(verSuffix)")
        for (l, zh, en) in localizedLabels { l.stringValue = L(zh, en) }
        for (b, zh, en) in localizedButtons { b.title = L(zh, en) }
        for (t, l) in triggerLabels { l.stringValue = t.title }
        for (_, (tl, tzh, ten, hl, hzh, hen)) in sliderLabels {
            tl.stringValue = L(tzh, ten)
            hl.stringValue = L(hzh, hen)
        }
        tabs.setLabel(L("按键绑定", "Key Bindings"), forSegment: 0)
        tabs.setLabel(L("手势与灵敏度", "Gestures & Sensitivity"), forSegment: 1)
        tabs.setLabel(L("排除的应用", "Excluded Apps"), forSegment: 2)
        nameField.placeholderString = L("例如：左上键", "e.g. Top Left")
        sideAddButton.toolTip = L("点一下，然后按下轨迹球上的实体键，自动识别它的编号",
                                  "Click, then press a physical button on your trackball to detect its number")
        for item in presetPopup.itemArray {
            guard let raw = item.representedObject as? String, let p = PresetID(rawValue: raw) else { continue }
            item.title = p.shortDisplayName
        }
        for item in enginePopup.itemArray {
            guard let raw = item.representedObject as? String, let m = GestureEngineMode(rawValue: raw) else { continue }
            item.title = m == .nativeSmooth ? L("原生跟手（native_smooth）", "Native Smooth (native_smooth)")
                                            : L("快捷键兼容（shortcut_trigger）", "Shortcut Compatible (shortcut_trigger)")
        }
        for t in Trigger.allCases {
            guard let pop = actionPopups[t] else { continue }
            for item in pop.itemArray {
                guard let raw = item.representedObject as? String, let a = GestureAction(rawValue: raw) else { continue }
                item.title = actionTitle(a, trigger: t)
            }
        }
        updateAppScopeButton()
    }

    // 顶部
    private let presetPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let resetButton = NSButton(title: "", target: nil, action: nil)
    private let openConfigTop = NSButton(title: "", target: nil, action: nil)
    private let exportButton = NSButton(title: "", target: nil, action: nil)
    private let importButton = NSButton(title: "", target: nil, action: nil)
    private let presetHint = label("", size: 11, color: .secondaryLabelColor)
    private var longLeftTitleLabel: NSTextField?
    private var longLeftHintLabel: NSTextField?
    private var dragHoldTitleLabel: NSTextField?
    private var dragHoldHintLabel: NSTextField?
    private var hasPermission: Bool { AXIsProcessTrusted() }
    private let banner = NSView()
    private let bannerText = label("请按下轨迹球上的任意实体键…（按 Esc 或点「取消」退出）", size: 13, weight: .medium)
    private let cancelCaptureButton = NSButton(title: "", target: nil, action: nil)
    private var bannerHeight: NSLayoutConstraint!
    private let tabs = NSSegmentedControl(labels: ["按键绑定", "手势与灵敏度", "排除的应用"], trackingMode: .selectOne, target: nil, action: nil)
    private let bindingsPane = NSView()
    private let paramsPane = NSView()
    private let excludedPane = NSView()
    private let excludedTable = NSTableView()
    private let excludedEmptyHint = label("", size: 13, color: .secondaryLabelColor)
    private let addAppButton = NSButton(title: "", target: nil, action: nil)
    private let addRunningAppButton = NSButton(title: "", target: nil, action: nil)
    private let removeExcludedButton = NSButton(title: "", target: nil, action: nil)

    // 左栏
    private let table = NSTableView()
    private let removeButton = NSButton(title: "－ 删除", target: nil, action: nil)
    private let sideAddButton = NSButton(title: "＋ 录制添加", target: nil, action: nil)

    // 右栏编辑器
    private let editorBadge = BadgeView()
    private let editorBetaTag = label("Beta", size: 10, weight: .semibold, color: .systemOrange)
    private let nameField = NSTextField()
    private let numberField = NSTextField()
    private let numberStepper = NSStepper()
    private let rerecordButton = NSButton(title: "重新录制键号", target: nil, action: nil)
    private let duplicateWarning = label("", size: 11, color: .systemOrange)
    private var actionPopups: [Trigger: NSPopUpButton] = [:]
    private var shortcutButtons: [Trigger: NSButton] = [:]
    private let editorContainer = NSView()
    private let appScopeButton = NSButton(title: "", target: nil, action: nil)
    private let appScopeHint = label("", size: 11, color: .secondaryLabelColor)
    private var selectedProfileBundleId: String?
    private var capturingShortcutTrigger: Trigger?
    private var shortcutMonitor: Any?
    private let emptyHint = label("", size: 13, color: .secondaryLabelColor)

    // 参数页
    private let enginePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let naturalSwitch = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let lockSwitch = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let reverseRotation = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private var sliders: [String: (NSSlider, NSTextField, String)] = [:]
    /// 向左长滚打开通知中心的持续时间：拖动拉条只改界面，点底部「保存」才写入并生效
    private let longLeftSlider = NSSlider(value: 270, minValue: 200, maxValue: 1500, target: nil, action: nil)
    private let longLeftValue = label("", size: 12, color: .secondaryLabelColor)
    /// 三指拖移读秒（按键 3 长按进入拖动模式的时长，秒）：同样只改草稿，点底部「保存」才写入并生效
    private let dragHoldSlider = NSSlider(value: 0.8, minValue: 0.3, maxValue: 3.0, target: nil, action: nil)
    private let dragHoldValue = label("", size: 12, color: .secondaryLabelColor)
    private let chordWindowField = NSTextField()
    private let chordWindowUnitLabel = label("ms", size: 12, color: .secondaryLabelColor)

    // 底部保存栏
    private let dirtyStatusLabel = label("", size: 12, color: .secondaryLabelColor)
    private let revertButton = NSButton(title: "", target: nil, action: nil)
    private let saveButton = NSButton(title: "", target: nil, action: nil)

    /// 当前选中的按键组合（单键为 [n]，组合键为排序去重后的 [a, b, ...]）
    private var selectedCombo: [Int]?
    private var refreshing = false
    private var captureMode: CaptureMode = .none
    private enum CaptureMode { case none, add, rerecord }

    /// 窗口草稿：所有编辑先改这里，点击「保存」后才写入 ConfigManager 并生效
    private var draftConfig: AppConfig = ConfigManager.shared.config
    private var config: AppConfig { draftConfig }
    private var isDirty: Bool { draftConfig != ConfigManager.shared.config }
    private var activeButtons: [ButtonMapping] {
        if let id = selectedProfileBundleId, let p = draftConfig.profile(for: id) {
            return p.buttons
        }
        return draftConfig.buttons
    }
    private var buttons: [ButtonMapping] {
        activeButtons.sorted { a, b in
            let ae = a.effectiveButtons, be = b.effectiveButtons
            if ae.count != be.count { return ae.count < be.count }
            return ae.lexicographicallyPrecedes(be)
        }
    }
    private var excludedApps: [String] { config.excludedBundleIds }

    private override init() { super.init() }

    // MARK: 显示

    func show() {
        if !built { build() }
        if !isDirty {
            draftConfig = ConfigManager.shared.config
        }
        refreshAll()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    // MARK: 构建界面

    private func build() {
        built = true
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 820, height: 700),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable],
                         backing: .buffered, defer: false)
        let appVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
        let verSuffix = appVersion.isEmpty ? "" : " (v\(appVersion))"
        w.title = L("TrackballPad · 按键绑定与设置\(verSuffix)", "TrackballPad · Key Binding & Settings\(verSuffix)")
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 720, height: 520)
        w.delegate = self
        w.center()
        window = w
        guard let content = w.contentView else { return }

        // 顶部：预设 + 添加
        presetPopup.target = self
        presetPopup.action = #selector(presetChanged)
        for p in PresetLibrary.builtIn { presetPopup.addItem(withTitle: p.shortDisplayName); presetPopup.lastItem?.representedObject = p.rawValue }
        presetPopup.menu?.addItem(.separator())
        presetPopup.addItem(withTitle: PresetID.custom.shortDisplayName)
        presetPopup.lastItem?.representedObject = PresetID.custom.rawValue

        _ = locButton(resetButton, "重置为预设默认", "Reset to Preset Defaults")
        resetButton.target = self
        resetButton.action = #selector(resetPreset)
        resetButton.bezelStyle = .rounded

        _ = locButton(openConfigTop, "在编辑器中打开 config.json…", "Open config.json…")
        openConfigTop.target = self
        openConfigTop.action = #selector(openConfigFile)
        openConfigTop.bezelStyle = .rounded
        let revealConfigTop = locButton(NSButton(title: "", target: self, action: #selector(revealConfigFile)), "在访达中显示", "Show in Finder")
        revealConfigTop.bezelStyle = .rounded
        let topRow = hstack([loc("预设方案", "Preset", weight: .medium), presetPopup, resetButton, spacer(), openConfigTop, revealConfigTop], spacing: 8)
        let hintRow = hstack([presetHint])

        // 录制状态横幅
        banner.wantsLayer = true
        banner.layer?.cornerRadius = 8
        banner.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor
        banner.translatesAutoresizingMaskIntoConstraints = false
        let dot = NSImageView()
        if let img = NSImage(systemSymbolName: "record.circle", accessibilityDescription: nil) {
            dot.image = img
            dot.contentTintColor = .systemRed
        }
        _ = locButton(cancelCaptureButton, "取消", "Cancel")
        cancelCaptureButton.target = self
        cancelCaptureButton.action = #selector(cancelCaptureClicked)
        cancelCaptureButton.bezelStyle = .rounded
        let bannerRow = hstack([dot, bannerText, spacer(), cancelCaptureButton])
        bannerRow.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(bannerRow)
        bannerHeight = banner.heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            bannerRow.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            bannerRow.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -8),
            bannerRow.centerYAnchor.constraint(equalTo: banner.centerYAnchor),
            bannerHeight,
        ])
        banner.isHidden = true

        tabs.target = self
        tabs.action = #selector(tabChanged)
        tabs.selectedSegment = 0
        tabs.segmentStyle = .rounded

        buildBindingsPane()
        buildParamsPane()
        buildExcludedPane()

        let footerDivider = NSBox()
        footerDivider.boxType = .separator
        footerDivider.translatesAutoresizingMaskIntoConstraints = false

        _ = locButton(revertButton, "放弃更改", "Revert")
        revertButton.target = self
        revertButton.action = #selector(revertChanges)
        revertButton.bezelStyle = .rounded

        _ = locButton(saveButton, "保存", "Save")
        saveButton.target = self
        saveButton.action = #selector(saveChanges)
        saveButton.bezelStyle = .rounded
        saveButton.keyEquivalent = "\r"

        _ = locButton(exportButton, "导出配置…", "Export…")
        exportButton.target = self
        exportButton.action = #selector(exportConfig)
        exportButton.bezelStyle = .rounded
        exportButton.toolTip = L("将当前配置导出为 JSON 备份文件", "Export current settings to a JSON backup file")

        _ = locButton(importButton, "导入配置…", "Import…")
        importButton.target = self
        importButton.action = #selector(importConfig)
        importButton.bezelStyle = .rounded
        importButton.toolTip = L("从 JSON 备份文件导入配置（需点「保存」生效）", "Import settings from a JSON backup file (click “Save” to apply)")

        let footerRow = hstack([exportButton, importButton, dirtyStatusLabel, spacer(), revertButton, saveButton], spacing: 8)

        let root = vstack([topRow, hintRow, banner, hstack([tabs]), bindingsPane, paramsPane, excludedPane, footerDivider, footerRow], spacing: 10)
        root.alignment = .leading
        root.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            root.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14),
            topRow.widthAnchor.constraint(equalTo: root.widthAnchor),
            banner.widthAnchor.constraint(equalTo: root.widthAnchor),
            bindingsPane.widthAnchor.constraint(equalTo: root.widthAnchor),
            paramsPane.widthAnchor.constraint(equalTo: root.widthAnchor),
            excludedPane.widthAnchor.constraint(equalTo: root.widthAnchor),
            footerDivider.widthAnchor.constraint(equalTo: root.widthAnchor),
            footerRow.widthAnchor.constraint(equalTo: root.widthAnchor),
        ])
        paramsPane.isHidden = true
        excludedPane.isHidden = true
        bindingsPane.setContentHuggingPriority(.init(1), for: .vertical)
        paramsPane.setContentHuggingPriority(.init(1), for: .vertical)
        excludedPane.setContentHuggingPriority(.init(1), for: .vertical)

        // 录制时：只有左键直接点在「取消」按钮上才放行给界面；
        // 光标停在窗口其他位置时按 1+2 / 1+3 / 1+2+4 也能完整录下左键 1。
        EventInterceptor.shared.captureShouldPassLeftClick = { [weak self] cgPoint in
            guard let self, let w = self.window, w.isVisible, !self.banner.isHidden else { return false }
            let screenPoint = Self.appKitPoint(fromCG: cgPoint)
            let windowPoint = w.convertPoint(fromScreen: screenPoint)
            let btnPoint = self.cancelCaptureButton.convert(windowPoint, from: nil)
            return self.cancelCaptureButton.bounds.contains(btnPoint)
        }
    }

    private static func appKitPoint(fromCG p: CGPoint) -> NSPoint {
        // CGEvent 坐标原点在主屏幕左上角，AppKit 在左下角
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return NSPoint(x: p.x, y: primaryHeight - p.y)
    }


    private func buildBindingsPane() {
        // 左栏列表
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("button"))
        col.resizingMask = .autoresizingMask
        table.addTableColumn(col)
        table.headerView = nil
        table.rowHeight = 52
        table.style = .inset
        table.allowsMultipleSelection = false
        table.dataSource = self
        table.delegate = self
        table.backgroundColor = .clear
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let sideAdd = sideAddButton
        _ = locButton(sideAdd, "＋ 录制添加", "+ Record & Add")
        sideAdd.target = self
        sideAdd.action = #selector(startAddCapture)
        sideAdd.bezelStyle = .rounded
        sideAdd.keyEquivalent = "n"
        sideAdd.keyEquivalentModifierMask = .command
        _ = locButton(removeButton, "－ 删除", "− Delete")
        removeButton.target = self
        removeButton.action = #selector(deleteSelected)
        removeButton.bezelStyle = .rounded
        let sideButtons = hstack([sideAdd, removeButton])

        let left = NSView()
        left.wantsLayer = true
        left.layer?.cornerRadius = 10
        left.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.04).cgColor
        left.translatesAutoresizingMaskIntoConstraints = false
        sideButtons.translatesAutoresizingMaskIntoConstraints = false
        left.addSubview(scroll)
        left.addSubview(sideButtons)
        NSLayoutConstraint.activate([
            left.widthAnchor.constraint(equalToConstant: 230),
            scroll.topAnchor.constraint(equalTo: left.topAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 2),
            scroll.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -2),
            scroll.bottomAnchor.constraint(equalTo: sideButtons.topAnchor, constant: -6),
            sideButtons.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 8),
            sideButtons.bottomAnchor.constraint(equalTo: left.bottomAnchor, constant: -8),
        ])

        // 右栏编辑器
        editorContainer.translatesAutoresizingMaskIntoConstraints = false
        editorBadge.translatesAutoresizingMaskIntoConstraints = false

        nameField.delegate = self
        nameField.placeholderString = L("例如：左上键", "e.g. Top Left")
        nameField.translatesAutoresizingMaskIntoConstraints = false
        nameField.widthAnchor.constraint(equalToConstant: 260).isActive = true

        numberField.delegate = self
        numberField.alignment = .center
        numberField.formatter = {
            let f = NumberFormatter()
            f.allowsFloats = false
            f.minimum = 1
            f.maximum = 32
            return f
        }()
        numberField.translatesAutoresizingMaskIntoConstraints = false
        numberField.widthAnchor.constraint(equalToConstant: 48).isActive = true
        numberStepper.minValue = 1
        numberStepper.maxValue = 32
        numberStepper.increment = 1
        numberStepper.valueWraps = false
        numberStepper.target = self
        numberStepper.action = #selector(stepperChanged)

        _ = locButton(rerecordButton, "重新录制键号", "Re-record Button")
        rerecordButton.target = self
        rerecordButton.action = #selector(startRerecordCapture)
        rerecordButton.bezelStyle = .rounded

        editorBetaTag.wantsLayer = true
        editorBetaTag.layer?.cornerRadius = 4
        editorBetaTag.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.15).cgColor
        editorBetaTag.alignment = .center
        editorBetaTag.translatesAutoresizingMaskIntoConstraints = false
        editorBetaTag.widthAnchor.constraint(equalToConstant: 34).isActive = true
        editorBetaTag.isHidden = true
        let header = hstack([editorBadge, editorBetaTag, loc("名称", "Name"), nameField], spacing: 8)
        let numberRow = hstack([loc("实体按键编号", "Physical Button Number"), numberField, numberStepper, rerecordButton,
                                loc("（1 = 左键，2 = 右键，3 = 第 3 键…）", "(1 = left, 2 = right, 3 = button 3…)", size: 11, color: .secondaryLabelColor)])
        let warnRow = hstack([duplicateWarning])

        let grid = NSGridView(numberOfColumns: 2, rows: 0)
        grid.rowSpacing = 8
        grid.columnSpacing = 12
        grid.column(at: 0).xPlacement = .trailing
        for t in Trigger.allCases {
            let tl = label(t.title)
            triggerLabels[t] = tl
            let title = hstack([symbolView(t.symbol), tl], spacing: 6)
            let popup = NSPopUpButton(frame: .zero, pullsDown: false)
            popup.target = self
            popup.action = #selector(actionChanged(_:))
            popup.tag = t.rawValue
            for a in GestureAction.allCases {
                popup.addItem(withTitle: actionTitle(a, trigger: t))
                popup.lastItem?.representedObject = a.rawValue
            }
            popup.translatesAutoresizingMaskIntoConstraints = false
            popup.widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
            actionPopups[t] = popup

            let scBtn = NSButton(title: "", target: self, action: #selector(shortcutButtonClicked(_:)))
            scBtn.bezelStyle = .rounded
            scBtn.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
            scBtn.tag = t.rawValue
            scBtn.translatesAutoresizingMaskIntoConstraints = false
            scBtn.widthAnchor.constraint(greaterThanOrEqualToConstant: 112).isActive = true
            scBtn.isHidden = true
            shortcutButtons[t] = scBtn

            grid.addRow(with: [title, hstack([popup, scBtn], spacing: 8)])
        }

        let note = loc("所有修改需点击右下角「保存」才会写入 config.json 并生效。下拉选「无」表示该操作不触发任何动作。",
                       "Click “Save” at the bottom right to apply changes to config.json. Choose “None” to make an action do nothing.", size: 11, color: .secondaryLabelColor)

        let form = vstack([header, numberRow, warnRow, separator(), grid, spacer(), note], spacing: 10)
        form.translatesAutoresizingMaskIntoConstraints = false
        editorContainer.addSubview(form)
        emptyHint.translatesAutoresizingMaskIntoConstraints = false
        localizedLabels.append((emptyHint, "左侧还没有按键。点「＋ 录制添加」后按下轨迹球上的实体键。", "No buttons yet. Click “+ Record & Add”, then press a physical button on your trackball."))
        editorContainer.addSubview(emptyHint)
        NSLayoutConstraint.activate([
            form.topAnchor.constraint(equalTo: editorContainer.topAnchor, constant: 4),
            form.leadingAnchor.constraint(equalTo: editorContainer.leadingAnchor, constant: 6),
            form.trailingAnchor.constraint(lessThanOrEqualTo: editorContainer.trailingAnchor),
            form.bottomAnchor.constraint(equalTo: editorContainer.bottomAnchor),
            emptyHint.centerXAnchor.constraint(equalTo: editorContainer.centerXAnchor),
            emptyHint.centerYAnchor.constraint(equalTo: editorContainer.centerYAnchor),
        ])
        form.identifier = NSUserInterfaceItemIdentifier("form")

        appScopeButton.bezelStyle = .rounded
        appScopeButton.target = self
        appScopeButton.action = #selector(showAppScopeMenu(_:))
        appScopeButton.imagePosition = .imageLeading
        appScopeButton.translatesAutoresizingMaskIntoConstraints = false
        appScopeButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 170).isActive = true

        let appScopeRow = hstack([loc("应用程序", "Application", weight: .medium), appScopeButton, appScopeHint, spacer()], spacing: 8)
        appScopeRow.translatesAutoresizingMaskIntoConstraints = false

        let split = hstack([left, editorContainer], spacing: 14)
        split.alignment = .top
        split.translatesAutoresizingMaskIntoConstraints = false
        bindingsPane.addSubview(appScopeRow)
        bindingsPane.addSubview(split)
        NSLayoutConstraint.activate([
            appScopeRow.topAnchor.constraint(equalTo: bindingsPane.topAnchor),
            appScopeRow.leadingAnchor.constraint(equalTo: bindingsPane.leadingAnchor),
            appScopeRow.trailingAnchor.constraint(equalTo: bindingsPane.trailingAnchor),
            split.topAnchor.constraint(equalTo: appScopeRow.bottomAnchor, constant: 10),
            split.bottomAnchor.constraint(equalTo: bindingsPane.bottomAnchor),
            split.leadingAnchor.constraint(equalTo: bindingsPane.leadingAnchor),
            split.trailingAnchor.constraint(equalTo: bindingsPane.trailingAnchor),
            left.heightAnchor.constraint(equalTo: split.heightAnchor),
            editorContainer.heightAnchor.constraint(equalTo: split.heightAnchor),
        ])
        editorContainer.setContentHuggingPriority(.init(1), for: .horizontal)
    }

    private func symbolView(_ name: String) -> NSView {
        let iv = NSImageView()
        iv.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        iv.contentTintColor = .secondaryLabelColor
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.widthAnchor.constraint(equalToConstant: 16).isActive = true
        return iv
    }

    private func separator() -> NSView {
        let b = NSBox()
        b.boxType = .separator
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 440).isActive = true
        return b
    }

    private func actionTitle(_ a: GestureAction, trigger: Trigger) -> String {
        switch a {
        case .passthrough:
            return L("默认", "Default")
        case .none:
            return L("无", "None")
        default:
            return a.displayName
        }
    }

    private func buildParamsPane() {
        enginePopup.target = self
        enginePopup.action = #selector(engineChanged)
        for m in GestureEngineMode.allCases {
            enginePopup.addItem(withTitle: m == .nativeSmooth ? L("原生跟手（native_smooth）", "Native Smooth (native_smooth)") : L("快捷键兼容（shortcut_trigger）", "Shortcut Compatible (shortcut_trigger)"))
            enginePopup.lastItem?.representedObject = m.rawValue
        }
        _ = locButton(naturalSwitch, "自然滑动方向（与手指滑动方向一致）", "Natural swipe direction (matches finger movement)")
        _ = locButton(lockSwitch, "手势期间锁定光标不动", "Keep the pointer still during gestures")
        _ = locButton(reverseRotation, "反转旋转方向", "Reverse rotation direction")
        naturalSwitch.target = self
        naturalSwitch.action = #selector(toggleChanged(_:))
        lockSwitch.target = self
        lockSwitch.action = #selector(toggleChanged(_:))
        reverseRotation.target = self
        reverseRotation.action = #selector(reverseRotationChanged)

        func sliderRow(_ key: String, title: (String, String), min: Double, max: Double, unit: String, hint: (String, String)) -> NSView {
            let s = NSSlider(value: min, minValue: min, maxValue: max, target: self, action: #selector(sliderChanged(_:)))
            s.identifier = NSUserInterfaceItemIdentifier(key)
            s.isContinuous = true
            s.translatesAutoresizingMaskIntoConstraints = false
            s.widthAnchor.constraint(equalToConstant: 260).isActive = true
            let v = label("", size: 12, color: .secondaryLabelColor)
            v.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalToConstant: 64).isActive = true
            sliders[key] = (s, v, unit)
            let t = loc(title.0, title.1)
            t.translatesAutoresizingMaskIntoConstraints = false
            t.widthAnchor.constraint(equalToConstant: 130).isActive = true
            let h = loc(hint.0, hint.1, size: 11, color: .tertiaryLabelColor)
            sliderLabels[key] = (t, title.0, title.1, h, hint.0, hint.1)
            return hstack([t, s, v, h], spacing: 8)
        }

        let title1 = loc("手势引擎", "Gesture Engine", weight: .semibold)
        let title2 = loc("方向与光标", "Direction & Pointer", weight: .semibold)
        let title3 = loc("灵敏度", "Sensitivity", weight: .semibold)
        let title4 = loc("判定参数", "Detection", weight: .semibold)

        func chordWindowRow() -> NSView {
            let s = NSSlider(value: 60, minValue: 0, maxValue: 5000, target: self, action: #selector(sliderChanged(_:)))
            s.identifier = NSUserInterfaceItemIdentifier("chordWindow")
            s.isContinuous = true
            s.translatesAutoresizingMaskIntoConstraints = false
            s.widthAnchor.constraint(equalToConstant: 260).isActive = true

            chordWindowField.delegate = self
            chordWindowField.alignment = .right
            chordWindowField.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            chordWindowField.formatter = {
                let f = NumberFormatter()
                f.allowsFloats = false
                f.minimum = 0
                f.maximum = 5000
                return f
            }()
            chordWindowField.translatesAutoresizingMaskIntoConstraints = false
            chordWindowField.widthAnchor.constraint(equalToConstant: 52).isActive = true

            sliders["chordWindow"] = (s, chordWindowField, "ms")
            let t = loc("组合键同时窗口", "Chord Timing Window")
            t.translatesAutoresizingMaskIntoConstraints = false
            t.widthAnchor.constraint(equalToConstant: 130).isActive = true
            let h = loc("建议60ms左右", "Suggest ~60ms", size: 11, color: .tertiaryLabelColor)
            sliderLabels["chordWindow"] = (t, "组合键同时窗口", "Chord Timing Window", h, "建议60ms左右", "Suggest ~60ms")
            return hstack([t, s, chordWindowField, chordWindowUnitLabel, h], spacing: 8)
        }

        longLeftSlider.target = self
        longLeftSlider.action = #selector(longLeftSliderChanged(_:))
        longLeftSlider.isContinuous = true
        longLeftSlider.translatesAutoresizingMaskIntoConstraints = false
        longLeftSlider.widthAnchor.constraint(equalToConstant: 260).isActive = true
        longLeftValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        longLeftValue.translatesAutoresizingMaskIntoConstraints = false
        longLeftValue.widthAnchor.constraint(equalToConstant: 64).isActive = true
        let longLeftTitle = loc("向左长滚打开通知中心的持续时间", "Hold time for long left roll to open Notification Center")
        longLeftTitleLabel = longLeftTitle
        longLeftTitle.translatesAutoresizingMaskIntoConstraints = false
        longLeftTitle.widthAnchor.constraint(equalToConstant: 130).isActive = true
        longLeftTitle.maximumNumberOfLines = 3
        longLeftTitle.lineBreakMode = .byWordWrapping
        let longLeftHint = loc("按住按键 2 向左滚球，从识别为左滚起持续达到此时长再松手 = 通知中心；更早松手 = 后退。拖动后点窗口右下角「保存」生效。",
                               "Hold button 2 and roll left: release after this time = Notification Center; release earlier = Back. Click Save at the bottom right to apply.",
                               size: 11, color: .tertiaryLabelColor)
        longLeftHint.maximumNumberOfLines = 3
        longLeftHint.lineBreakMode = .byWordWrapping
        longLeftHintLabel = longLeftHint

        dragHoldSlider.target = self
        dragHoldSlider.action = #selector(dragHoldSliderChanged(_:))
        dragHoldSlider.isContinuous = true
        dragHoldSlider.translatesAutoresizingMaskIntoConstraints = false
        dragHoldSlider.widthAnchor.constraint(equalToConstant: 260).isActive = true
        dragHoldValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        dragHoldValue.translatesAutoresizingMaskIntoConstraints = false
        dragHoldValue.widthAnchor.constraint(equalToConstant: 64).isActive = true
        let dragHoldTitle = loc("三指拖移读秒", "Three-Finger Drag Hold Time")
        dragHoldTitleLabel = dragHoldTitle
        dragHoldTitle.translatesAutoresizingMaskIntoConstraints = false
        dragHoldTitle.widthAnchor.constraint(equalToConstant: 130).isActive = true
        dragHoldTitle.maximumNumberOfLines = 3
        dragHoldTitle.lineBreakMode = .byWordWrapping
        let dragHoldHint = loc("按住按键 3 且滚球不动，指针旁的圆圈读满此时长后进入拖动模式；进入后不用再按住按键 3，拖动模式会一直保持，直接滚球即可拖动，再按一下按键 3 放下并退出。读满前松开 = 短按，读满前滚球 = 原来的滑动手势。拖动后点窗口右下角「保存」生效。",
                               "Hold button 3 with the ball still: when the ring beside the pointer fills after this time, drag mode starts. After that you don't need to keep holding button 3: drag mode stays on, roll the ball to drag, and press button 3 again to drop and exit. Release before it fills = short press; roll before it fills = the usual swipe. Click Save at the bottom right to apply.",
                               size: 11, color: .tertiaryLabelColor)
        dragHoldHint.maximumNumberOfLines = 4
        dragHoldHint.lineBreakMode = .byWordWrapping
        dragHoldHintLabel = dragHoldHint

        let stack = vstack([
            title1,
            hstack([loc("手势引擎", "Gesture Engine"), enginePopup]),
            separator(),
            title2,
            naturalSwitch,
            lockSwitch,
            separator(),
            title3,
            sliderRow("swipe", title: ("滑动灵敏度", "Swipe Sensitivity"), min: 0.2, max: 3.0, unit: "×", hint: ("切桌面 / 调度中心等跟手速度", "Speed of Spaces / Mission Control tracking")),
            sliderRow("zoom", title: ("缩放灵敏度", "Zoom Sensitivity"), min: 0.2, max: 3.0, unit: "×", hint: ("捏合缩放速度", "Pinch zoom speed")),
            sliderRow("rotation", title: ("旋转灵敏度", "Rotation Sensitivity"), min: 0.1, max: 3.0, unit: "×", hint: ("按住 + 扭球旋转", "Hold + twist to rotate")),
            hstack([spacerView(130), reverseRotation]),
            separator(),
            title4,
            sliderRow("doubleTap", title: ("双击判定窗口", "Double-Tap Window"), min: 100, max: 350, unit: "ms", hint: ("两下之间最长间隔", "Longest gap between two taps")),
            chordWindowRow(),
            sliderRow("drag", title: ("拖拽触发阈值", "Drag Threshold"), min: 8, max: 40, unit: "px", hint: ("滚球移动超过此距离才算拖动", "Rolling farther than this counts as a drag")),
            hstack([longLeftTitle, longLeftSlider, longLeftValue], spacing: 8),
            hstack([spacerView(130), longLeftHint], spacing: 8),
            hstack([dragHoldTitle, dragHoldSlider, dragHoldValue], spacing: 8),
            hstack([spacerView(130), dragHoldHint], spacing: 8),
        ], spacing: 9)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let doc = FlippedView()
        doc.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(stack)
        scroll.documentView = doc
        paramsPane.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: paramsPane.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: paramsPane.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: paramsPane.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: paramsPane.trailingAnchor),
            doc.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            doc.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            doc.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            stack.topAnchor.constraint(equalTo: doc.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: doc.leadingAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: doc.bottomAnchor, constant: -8),
        ])
    }

    private func spacerView(_ width: CGFloat) -> NSView {
        let v = NSView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: width).isActive = true
        return v
    }

    private func buildExcludedPane() {
        let desc = loc(
            "切换到以下应用时，TrackballPad 会自动暂停手势拦截并将轨迹球事件原样放行，避免与鼠标/轨迹球驱动的应用专属映射冲突。",
            "When any of the apps below is active, TrackballPad automatically pauses gestures and passes trackball events through, avoiding conflicts with per-app driver profiles.",
            size: 12, color: .secondaryLabelColor
        )
        desc.lineBreakMode = .byWordWrapping
        desc.maximumNumberOfLines = 0

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("excludedApp"))
        col.resizingMask = .autoresizingMask
        excludedTable.addTableColumn(col)
        excludedTable.headerView = nil
        excludedTable.rowHeight = 46
        excludedTable.style = .inset
        excludedTable.allowsMultipleSelection = true
        excludedTable.dataSource = self
        excludedTable.delegate = self
        excludedTable.backgroundColor = .clear

        let scroll = NSScrollView()
        scroll.documentView = excludedTable
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let listBox = NSView()
        listBox.wantsLayer = true
        listBox.layer?.cornerRadius = 10
        listBox.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.04).cgColor
        listBox.translatesAutoresizingMaskIntoConstraints = false
        listBox.addSubview(scroll)

        excludedEmptyHint.translatesAutoresizingMaskIntoConstraints = false
        excludedEmptyHint.alignment = .center
        localizedLabels.append((
            excludedEmptyHint,
            "还没有排除的应用。点击下方按钮添加，或在菜单栏里一键排除当前应用。",
            "No excluded apps yet. Add one below, or exclude the active app directly from the menu bar."
        ))
        listBox.addSubview(excludedEmptyHint)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: listBox.topAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: listBox.leadingAnchor, constant: 4),
            scroll.trailingAnchor.constraint(equalTo: listBox.trailingAnchor, constant: -4),
            scroll.bottomAnchor.constraint(equalTo: listBox.bottomAnchor, constant: -6),
            excludedEmptyHint.centerXAnchor.constraint(equalTo: listBox.centerXAnchor),
            excludedEmptyHint.centerYAnchor.constraint(equalTo: listBox.centerYAnchor),
            excludedEmptyHint.leadingAnchor.constraint(greaterThanOrEqualTo: listBox.leadingAnchor, constant: 16),
            excludedEmptyHint.trailingAnchor.constraint(lessThanOrEqualTo: listBox.trailingAnchor, constant: -16),
        ])

        _ = locButton(addAppButton, "＋ 选择应用…", "+ Choose App…")
        addAppButton.target = self
        addAppButton.action = #selector(chooseExcludedApp)
        addAppButton.bezelStyle = .rounded

        _ = locButton(addRunningAppButton, "从运行中应用添加 ▾", "Add Running App ▾")
        addRunningAppButton.target = self
        addRunningAppButton.action = #selector(showRunningAppsMenu(_:))
        addRunningAppButton.bezelStyle = .rounded

        _ = locButton(removeExcludedButton, "－ 移除", "− Remove")
        removeExcludedButton.target = self
        removeExcludedButton.action = #selector(removeSelectedExcludedApps)
        removeExcludedButton.bezelStyle = .rounded

        let btnRow = hstack([addAppButton, addRunningAppButton, removeExcludedButton, spacer()], spacing: 8)
        let layout = vstack([desc, listBox, btnRow], spacing: 10)
        layout.translatesAutoresizingMaskIntoConstraints = false
        excludedPane.addSubview(layout)
        NSLayoutConstraint.activate([
            layout.topAnchor.constraint(equalTo: excludedPane.topAnchor, constant: 4),
            layout.leadingAnchor.constraint(equalTo: excludedPane.leadingAnchor),
            layout.trailingAnchor.constraint(equalTo: excludedPane.trailingAnchor),
            layout.bottomAnchor.constraint(equalTo: excludedPane.bottomAnchor),
            desc.widthAnchor.constraint(equalTo: layout.widthAnchor),
            listBox.widthAnchor.constraint(equalTo: layout.widthAnchor),
            btnRow.widthAnchor.constraint(equalTo: layout.widthAnchor),
        ])
        listBox.setContentHuggingPriority(.init(1), for: .vertical)
    }

    private func appDisplayInfo(for bundleId: String) -> (name: String, icon: NSImage) {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            let bundle = Bundle(url: url)
            let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? FileManager.default.displayName(atPath: url.path)
            return (name, icon)
        }
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleId }) {
            let icon = running.icon ?? NSWorkspace.shared.icon(for: .applicationBundle)
            return (running.localizedName ?? bundleId, icon)
        }
        let fallbackIcon = NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil)
            ?? NSWorkspace.shared.icon(for: .applicationBundle)
        return (bundleId, fallbackIcon)
    }

    // MARK: 刷新

    /// 外部配置变化（菜单切换预设、快捷键排除应用或外部编辑 config.json）后刷新
    func configDidChange() {
        guard built, window?.isVisible == true else { return }
        if !isDirty {
            draftConfig = ConfigManager.shared.config
            refreshAll()
        } else {
            updateSaveBar()
        }
    }

    private func updateSaveBar() {
        let editable = hasPermission
        let dirty = isDirty
        saveButton.isEnabled = editable && dirty
        revertButton.isEnabled = editable && dirty
        window?.isDocumentEdited = editable && dirty
        if !editable {
            dirtyStatusLabel.textColor = .secondaryLabelColor
            dirtyStatusLabel.stringValue = L("更新前建议导出配置。", "Tip: Export settings before updating.")
        } else if dirty {
            dirtyStatusLabel.textColor = .systemOrange
            dirtyStatusLabel.stringValue = L("有未保存的更改 — 点击「保存」后正式生效", "Unsaved changes — click “Save” to apply")
        } else {
            dirtyStatusLabel.textColor = .secondaryLabelColor
            dirtyStatusLabel.stringValue = L("所有设置已保存", "All settings saved")
        }
    }

    private func updateDraft(_ mutate: (inout AppConfig) -> Void) {
        mutate(&draftConfig)
        updateSaveBar()
    }

    private func commitPendingTextEdits() {
        if let combo = selectedCombo, nameField.currentEditor() != nil,
           let m = activeButtons.first(where: { $0.effectiveButtons == combo }),
           PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber) != nameField.stringValue {
            let text = nameField.stringValue
            mutateActiveButtons { list in
                if let i = list.firstIndex(where: { $0.effectiveButtons == combo }) {
                    list[i].label = text
                }
            }
        }
        if numberField.isEnabled, numberField.currentEditor() != nil {
            let newNumber = numberField.integerValue
            if let old = selectedCombo, old.count == 1, newNumber >= 1, [newNumber] != old,
               !activeButtons.contains(where: { $0.effectiveButtons == [newNumber] }) {
                selectedCombo = [newNumber]
                mutateActiveButtons { list in
                    if let i = list.firstIndex(where: { $0.effectiveButtons == old }) {
                        list[i].chordButtons = []
                        list[i].buttonNumber = newNumber
                    }
                }
            }
        }
        if chordWindowField.currentEditor() != nil {
            applyChordWindowFieldValue()
        }
    }

    @objc private func saveChanges() {
        commitPendingTextEdits()
        window?.makeFirstResponder(nil)
        let saved = draftConfig
        ConfigManager.shared.update { c in
            c = saved
        }
        draftConfig = ConfigManager.shared.config
        refreshAll()
        flash(L("设置已保存并生效 ✓", "Settings saved and applied ✓"))
    }

    @objc private func revertChanges() {
        window?.makeFirstResponder(nil)
        draftConfig = ConfigManager.shared.config
        if let id = selectedProfileBundleId, draftConfig.profile(for: id) == nil {
            selectedProfileBundleId = nil
        }
        selectedCombo = nil
        refreshAll()
        flash(L("已放弃未保存的更改，恢复为上次保存的状态。", "Reverted unsaved changes."))
    }

    private func refreshAll() {
        refreshing = true
        defer { refreshing = false }
        applyLanguage()
        let c = config

        // 预设
        if let idx = presetPopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == c.activePreset.rawValue }) {
            presetPopup.selectItem(at: idx)
        }
        presetHint.stringValue = c.activePreset == .custom
            ? L("当前为自定义方案：在下方修改任意按键后会自动标记为自定义。", "Custom preset: changing any button below keeps it marked as Custom.")
            : L("选择预设会替换全部按键映射（灵敏度等参数保留）。适用于任何多键轨迹球，也可录制按键自行调整。",
                "Choosing a preset replaces all button mappings (sensitivity and other settings are kept). Works with any multi-button trackball; you can also record buttons and adjust them yourself.")

        if let id = selectedProfileBundleId, c.profile(for: id) == nil {
            selectedProfileBundleId = nil
        }
        updateAppScopeButton()

        // 列表
        let list = buttons
        if selectedCombo == nil || !list.contains(where: { $0.effectiveButtons == selectedCombo }) {
            selectedCombo = list.first?.effectiveButtons
        }
        table.reloadData()
        if let combo = selectedCombo, let row = list.firstIndex(where: { $0.effectiveButtons == combo }) {
            table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        }
        removeButton.isEnabled = selectedCombo != nil
        refreshEditor()

        // 参数
        if let idx = enginePopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == c.gestureEngine.rawValue }) {
            enginePopup.selectItem(at: idx)
        }
        naturalSwitch.state = c.naturalSwipeDirection ? .on : .off
        lockSwitch.state = c.lockCursorDuringGesture ? .on : .off
        reverseRotation.state = c.rotationSensitivity < 0 ? .on : .off
        setSlider("swipe", c.swipeSensitivity)
        setSlider("zoom", c.zoomSensitivity)
        setSlider("rotation", abs(c.rotationSensitivity))
        setSlider("doubleTap", c.doubleTapIntervalMs)
        setSlider("chordWindow", c.chordSimultaneousWindowMs)
        setSlider("drag", c.dragThresholdPx)
        longLeftSlider.doubleValue = c.longLeftSwipeDurationMs
        longLeftValue.stringValue = "\(Int(c.longLeftSwipeDurationMs.rounded())) ms"
        dragHoldSlider.doubleValue = Self.clampDragHold(c.threeFingerDragHoldSeconds)
        dragHoldValue.stringValue = String(format: "%.1f s", Self.clampDragHold(c.threeFingerDragHoldSeconds))

        // 排除的应用
        excludedTable.reloadData()
        excludedEmptyHint.isHidden = !excludedApps.isEmpty
        removeExcludedButton.isEnabled = !excludedTable.selectedRowIndexes.isEmpty

        // 只有当全局或任一应用配置中存在组合键时，才允许调节「组合键同时窗口」
        let hasChord = c.buttons.contains(where: { $0.isChord })
            || c.appProfiles.contains(where: { $0.buttons.contains(where: { $0.isChord }) })
        if let (s, field, _) = sliders["chordWindow"] {
            s.isEnabled = hasChord
            field.isEnabled = hasChord
            field.isEditable = hasChord
            field.textColor = hasChord ? .labelColor : .disabledControlTextColor
            field.alphaValue = hasChord ? 1.0 : 0.55
            chordWindowUnitLabel.textColor = hasChord ? .secondaryLabelColor : .disabledControlTextColor
            if let (tl, _, _, hl, _, _) = sliderLabels["chordWindow"] {
                tl.textColor = hasChord ? .labelColor : .disabledControlTextColor
                hl.textColor = hasChord ? .tertiaryLabelColor : .disabledControlTextColor
            }
        }

        applyPermissionLock(hasPermission)
        updateSaveBar()
    }

    /// 未授予辅助功能权限时，禁用并灰显所有修改类控件（仅允许切换标签页与选中列表查看）
    private func applyPermissionLock(_ editable: Bool) {
        let alpha: CGFloat = editable ? 1.0 : 0.55
        let labelColor: NSColor = editable ? .labelColor : .disabledControlTextColor
        let secondaryColor: NSColor = editable ? .secondaryLabelColor : .disabledControlTextColor
        let tertiaryColor: NSColor = editable ? .tertiaryLabelColor : .disabledControlTextColor

        // 顶部提示与按钮
        if !editable {
            presetHint.textColor = .systemOrange
            presetHint.stringValue = L("⚠︎ 需要辅助功能权限才能修改（菜单栏顶部授权，无效请删旧重授）。",
                                       "⚠︎ Accessibility required to edit (grant in menu bar; re-add if invalid).")
        } else {
            presetHint.textColor = .secondaryLabelColor
        }
        presetPopup.isEnabled = editable
        presetPopup.alphaValue = alpha
        resetButton.isEnabled = editable
        resetButton.alphaValue = alpha
        openConfigTop.isEnabled = editable
        openConfigTop.alphaValue = alpha
        exportButton.isEnabled = true
        exportButton.alphaValue = 1.0
        importButton.isEnabled = editable
        importButton.alphaValue = alpha

        // 按键绑定页
        appScopeButton.isEnabled = editable
        appScopeButton.alphaValue = alpha
        sideAddButton.isEnabled = editable && banner.isHidden
        sideAddButton.alphaValue = alpha
        removeButton.isEnabled = editable && selectedCombo != nil
        removeButton.alphaValue = alpha

        let m = selectedMapping()
        let isChord = m?.isChord ?? false
        nameField.isEnabled = editable
        nameField.isEditable = editable
        nameField.alphaValue = alpha
        numberField.isEnabled = editable && !isChord
        numberField.isEditable = editable && !isChord
        numberField.alphaValue = (editable && !isChord) ? 1.0 : 0.55
        numberStepper.isEnabled = editable && !isChord
        numberStepper.alphaValue = (editable && !isChord) ? 1.0 : 0.55
        rerecordButton.isEnabled = editable && banner.isHidden
        rerecordButton.alphaValue = alpha
        for (_, popup) in actionPopups {
            popup.isEnabled = editable
            popup.alphaValue = alpha
        }
        for (_, btn) in shortcutButtons {
            btn.isEnabled = editable
            btn.alphaValue = alpha
        }

        // 手势与灵敏度页
        enginePopup.isEnabled = editable
        enginePopup.alphaValue = alpha
        naturalSwitch.isEnabled = editable
        naturalSwitch.alphaValue = alpha
        lockSwitch.isEnabled = editable
        lockSwitch.alphaValue = alpha
        reverseRotation.isEnabled = editable
        reverseRotation.alphaValue = alpha

        let c = config
        let hasChord = c.buttons.contains(where: { $0.isChord })
            || c.appProfiles.contains(where: { $0.buttons.contains(where: { $0.isChord }) })
        for (key, (s, field, _)) in sliders {
            let allow = editable && (key != "chordWindow" || hasChord)
            s.isEnabled = allow
            s.alphaValue = allow ? 1.0 : 0.55
            field.isEnabled = allow
            if key == "chordWindow" { field.isEditable = allow }
            field.textColor = allow ? .labelColor : .disabledControlTextColor
            field.alphaValue = allow ? 1.0 : 0.55
            if let (tl, _, _, hl, _, _) = sliderLabels[key] {
                tl.textColor = allow ? .labelColor : .disabledControlTextColor
                hl.textColor = allow ? .tertiaryLabelColor : .disabledControlTextColor
            }
            if key == "chordWindow" {
                chordWindowUnitLabel.textColor = allow ? .secondaryLabelColor : .disabledControlTextColor
            }
        }
        longLeftSlider.isEnabled = editable
        longLeftSlider.alphaValue = alpha
        longLeftValue.textColor = secondaryColor
        longLeftTitleLabel?.textColor = labelColor
        longLeftHintLabel?.textColor = tertiaryColor

        dragHoldSlider.isEnabled = editable
        dragHoldSlider.alphaValue = alpha
        dragHoldValue.textColor = secondaryColor
        dragHoldTitleLabel?.textColor = labelColor
        dragHoldHintLabel?.textColor = tertiaryColor

        // 排除的应用页
        addAppButton.isEnabled = editable
        addAppButton.alphaValue = alpha
        addRunningAppButton.isEnabled = editable
        addRunningAppButton.alphaValue = alpha
        removeExcludedButton.isEnabled = editable && !excludedTable.selectedRowIndexes.isEmpty
        removeExcludedButton.alphaValue = alpha
    }

    @objc private func longLeftSliderChanged(_ sender: NSSlider) {
        let v = (sender.doubleValue / 10).rounded() * 10
        sender.doubleValue = v
        longLeftValue.stringValue = "\(Int(v)) ms"
        updateDraft { $0.longLeftSwipeDurationMs = v }
    }

    private static func clampDragHold(_ v: Double) -> Double {
        v.isFinite ? min(3.0, max(0.3, v)) : 0.8
    }

    @objc private func dragHoldSliderChanged(_ sender: NSSlider) {
        let v = (sender.doubleValue * 10).rounded() / 10
        sender.doubleValue = v
        dragHoldValue.stringValue = String(format: "%.1f s", v)
        updateDraft { $0.threeFingerDragHoldSeconds = v }
    }

    private func setSlider(_ key: String, _ value: Double) {
        guard let (s, v, unit) = sliders[key] else { return }
        if key == "chordWindow" {
            let clamped = min(5000, max(0, value.rounded()))
            s.doubleValue = clamped
            if v.currentEditor() == nil {
                v.integerValue = Int(clamped)
            }
            return
        }
        s.doubleValue = value
        v.stringValue = formatValue(value, unit: unit)
    }

    private func applyChordWindowFieldValue() {
        let raw = chordWindowField.integerValue
        let clamped = Double(min(5000, max(0, raw)))
        chordWindowField.integerValue = Int(clamped)
        if let (s, _, _) = sliders["chordWindow"] {
            s.doubleValue = clamped
        }
        if draftConfig.chordSimultaneousWindowMs != clamped {
            updateDraft { $0.chordSimultaneousWindowMs = clamped }
        }
    }

    private func formatValue(_ v: Double, unit: String) -> String {
        if unit == "×" { return String(format: "%.2f ×", v) }
        if unit == "ms", v >= 1000 { return String(format: "%.2f s", v / 1000.0) }
        return "\(Int(v.rounded())) \(unit)"
    }

    private func selectedMapping() -> ButtonMapping? {
        guard let combo = selectedCombo else { return nil }
        return activeButtons.first { $0.effectiveButtons == combo }
    }

    private func refreshEditor() {
        let form = editorContainer.subviews.first { $0.identifier?.rawValue == "form" }
        guard let m = selectedMapping() else {
            form?.isHidden = true
            emptyHint.isHidden = false
            return
        }
        form?.isHidden = false
        emptyHint.isHidden = true
        editorBadge.set(m)
        editorBetaTag.isHidden = !m.isChord
        if nameField.currentEditor() == nil {
            nameField.stringValue = m.isChord && m.label.isEmpty
                ? L("组合键 \(m.comboDescription)", "Chord \(m.comboDescription)")
                : PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber)
        }
        if m.isChord {
            numberField.stringValue = m.comboDescription
            numberField.isEnabled = false
            numberStepper.isEnabled = false
        } else {
            if numberField.currentEditor() == nil { numberField.integerValue = m.buttonNumber }
            numberStepper.integerValue = m.buttonNumber
            numberField.isEnabled = true
            numberStepper.isEnabled = true
        }
        let dup = activeButtons.filter { $0.effectiveButtons == m.effectiveButtons }.count > 1
        duplicateWarning.stringValue = dup
            ? L("⚠︎ 有多个条目使用了 \(m.comboDescription)，只有第一个会生效。", "⚠︎ More than one entry uses \(m.comboDescription); only the first one takes effect.")
            : (m.isChord ? L("组合键需同时按住 \(m.comboDescription) 触发；如需改键请点「重新录制键号」。", "Chord triggers when \(m.comboDescription) are held together; click “Re-record Button” to change it.") : "")
        for t in Trigger.allCases {
            guard let p = actionPopups[t] else { continue }
            let a = t.get(m)
            if let idx = p.itemArray.firstIndex(where: { ($0.representedObject as? String) == a.rawValue }) {
                p.selectItem(at: idx)
            }
            if let btn = shortcutButtons[t] {
                let isCustom = (a == .customShortcut)
                btn.isHidden = !isCustom
                if isCustom {
                    if capturingShortcutTrigger == t {
                        btn.title = L("请按下快捷键…", "Press keys…")
                    } else if let sc = m.shortcut(for: t.slotKey) {
                        btn.title = sc.displayString
                    } else {
                        btn.title = L("点击录制", "Click to Record")
                    }
                }
            }
        }
    }

    private func summary(for m: ButtonMapping) -> String {
        var names: [String] = []
        for t in Trigger.allCases {
            let a = t.get(m)
            guard a != .none && a != .passthrough else { continue }
            let label = (a == .customShortcut) ? (m.shortcut(for: t.slotKey)?.displayString ?? a.displayName) : a.displayName
            if !names.contains(label) { names.append(label) }
        }
        if names.isEmpty {
            return m.shortPressAction == .passthrough ? L("默认点击", "Default Click") : L("未绑定手势", "No Gestures")
        }
        return names.prefix(3).joined(separator: " · ") + (names.count > 3 ? " …" : "")
    }

    // MARK: 表格

    func numberOfRows(in tableView: NSTableView) -> Int {
        if tableView === excludedTable { return excludedApps.count }
        return buttons.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        if tableView === excludedTable {
            let list = excludedApps
            guard row < list.count else { return nil }
            let bundleId = list[row]
            let info = appDisplayInfo(for: bundleId)
            let iconView = NSImageView()
            iconView.image = info.icon
            iconView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                iconView.widthAnchor.constraint(equalToConstant: 28),
                iconView.heightAnchor.constraint(equalToConstant: 28),
            ])
            let name = label(info.name, size: 13, weight: .medium)
            name.lineBreakMode = .byTruncatingTail
            let sub = label(bundleId, size: 11, color: .secondaryLabelColor)
            sub.lineBreakMode = .byTruncatingTail
            let text = vstack([name, sub], spacing: 2)
            let rowStack = hstack([iconView, text], spacing: 10)
            let cell = NSTableCellView()
            rowStack.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(rowStack)
            NSLayoutConstraint.activate([
                rowStack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
                rowStack.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -8),
                rowStack.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
            return cell
        }
        let list = buttons
        guard row < list.count else { return nil }
        let m = list[row]
        let badge = BadgeView()
        badge.set(m)
        let baseName = PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber)
        let name = label(baseName, size: 13, weight: .medium)
        name.lineBreakMode = .byTruncatingTail
        let titleRow: NSView
        if m.isChord {
            let beta = label("Beta", size: 9, weight: .semibold, color: .systemOrange)
            beta.wantsLayer = true
            beta.layer?.cornerRadius = 3
            beta.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.15).cgColor
            beta.alignment = .center
            beta.translatesAutoresizingMaskIntoConstraints = false
            beta.widthAnchor.constraint(equalToConstant: 28).isActive = true
            titleRow = hstack([name, beta], spacing: 4)
        } else {
            titleRow = name
        }
        let sub = label(summary(for: m), size: 11, color: .secondaryLabelColor)
        sub.lineBreakMode = .byTruncatingTail
        let text = vstack([titleRow, sub], spacing: 2)
        let row = hstack([badge, text], spacing: 10)
        let cell = NSTableCellView()
        row.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -4),
            row.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        if (notification.object as? NSTableView) === excludedTable {
            removeExcludedButton.isEnabled = hasPermission && !excludedTable.selectedRowIndexes.isEmpty
            return
        }
        guard !refreshing else { return }
        let list = buttons
        let row = table.selectedRow
        guard row >= 0, row < list.count else { return }
        stopShortcutCapture()
        selectedCombo = list[row].effectiveButtons
        window?.makeFirstResponder(nil)
        refreshing = true
        refreshEditor()
        applyPermissionLock(hasPermission)
        refreshing = false
    }

    // MARK: 配置写入

    private func mutateActiveButtons(_ mutate: (inout [ButtonMapping]) -> Void) {
        updateDraft { c in
            if let id = selectedProfileBundleId,
               let idx = c.appProfiles.firstIndex(where: { $0.bundleId == id }) {
                mutate(&c.appProfiles[idx].buttons)
            } else {
                let before = c.buttons
                mutate(&c.buttons)
                if c.buttons != before { c.activePreset = .custom }
            }
        }
    }

    /// 修改草稿中当前应用范围的按键映射（全局变更时标记为自定义；点击「保存」后生效）
    private func updateButtons(_ mutate: (inout [ButtonMapping]) -> Void) {
        mutateActiveButtons(mutate)
        refreshAll()
    }

    private func updateSelected(_ mutate: (inout ButtonMapping) -> Void) {
        guard let combo = selectedCombo else { return }
        updateButtons { list in
            guard let i = list.firstIndex(where: { $0.effectiveButtons == combo }) else { return }
            mutate(&list[i])
        }
    }

    // MARK: 动作

    @objc private func tabChanged() {
        stopShortcutCapture()
        let idx = tabs.selectedSegment
        bindingsPane.isHidden = idx != 0
        paramsPane.isHidden = idx != 1
        excludedPane.isHidden = idx != 2
    }

    // MARK: 排除的应用动作

    @objc private func chooseExcludedApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = L("添加", "Add")
        guard panel.runModal() == .OK else { return }
        let ownId = Bundle.main.bundleIdentifier
        var added = 0
        updateDraft { c in
            for url in panel.urls {
                guard let id = Bundle(url: url)?.bundleIdentifier, !id.isEmpty, id != ownId else { continue }
                if !c.excludedBundleIds.contains(id) {
                    c.excludedBundleIds.append(id)
                    added += 1
                }
            }
        }
        refreshAll()
        if added == 0 && !panel.urls.isEmpty {
            flash(L("所选应用已在排除列表中，或无法读取应用标识。", "Selected app is already excluded or has no bundle identifier."))
        }
    }

    @objc private func showRunningAppsMenu(_ sender: NSButton) {
        let menu = NSMenu()
        let ownId = Bundle.main.bundleIdentifier
        var seen = Set<String>()
        let apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> (id: String, name: String, icon: NSImage?)? in
                guard let id = app.bundleIdentifier, !id.isEmpty, id != ownId, seen.insert(id).inserted else { return nil }
                return (id, app.localizedName ?? id, app.icon)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        if apps.isEmpty {
            let empty = NSMenuItem(title: L("没有可添加的运行中应用", "No running apps available"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for app in apps {
                let item = NSMenuItem(title: app.name, action: #selector(toggleRunningAppExcluded(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = app.id
                item.state = config.isAppExcluded(app.id) ? .on : .off
                if let icon = app.icon?.copy() as? NSImage {
                    icon.size = NSSize(width: 18, height: 18)
                    item.image = icon
                }
                menu.addItem(item)
            }
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func toggleRunningAppExcluded(_ sender: NSMenuItem) {
        guard let bundleId = sender.representedObject as? String else { return }
        updateDraft { c in
            if let idx = c.excludedBundleIds.firstIndex(of: bundleId) {
                c.excludedBundleIds.remove(at: idx)
            } else {
                c.excludedBundleIds.append(bundleId)
            }
        }
        refreshAll()
    }

    @objc private func removeSelectedExcludedApps() {
        let selected = excludedTable.selectedRowIndexes
        guard !selected.isEmpty else { return }
        let list = excludedApps
        let toRemove = Set(selected.compactMap { $0 < list.count ? list[$0] : nil })
        guard !toRemove.isEmpty else { return }
        updateDraft { c in
            c.excludedBundleIds.removeAll { toRemove.contains($0) }
        }
        refreshAll()
    }

    @objc private func presetChanged() {
        guard !refreshing, let raw = presetPopup.selectedItem?.representedObject as? String,
              let p = PresetID(rawValue: raw) else { return }
        if p == config.activePreset { refreshAll(); return }
        if p == .custom {
            // 切换为自定义：保留当前按键作为起点（点击「保存」后生效）
            updateDraft { $0.activePreset = .custom }
            refreshAll()
            return
        }
        let alert = NSAlert()
        alert.messageText = L("切换到\(p.shortDisplayName)？", "Switch to \(p.shortDisplayName)?")
        alert.informativeText = L("这会用该预设替换草稿中的全部按键映射（点击「保存」后正式生效）。灵敏度等参数会保留。", "This replaces all draft button mappings with this preset (click “Save” to apply). Sensitivity and other settings are kept.")
        alert.addButton(withTitle: L("切换", "Switch"))
        alert.addButton(withTitle: L("取消", "Cancel"))
        if alert.runModal() == .alertFirstButtonReturn {
            updateDraft { c in
                c.activePreset = p
                c.buttons = PresetLibrary.buttons(for: p)
            }
            selectedCombo = nil
        }
        refreshAll()
    }

    @objc private func resetPreset() {
        let current = config.activePreset
        let target: PresetID = current == .custom ? .aFourFingerFull : current
        let alert = NSAlert()
        alert.messageText = L("重置为\(target.shortDisplayName)的默认按键？", "Reset to the default buttons of \(target.shortDisplayName)?")
        alert.informativeText = current == .custom
            ? L("当前是自定义方案，将恢复为方案 A 的默认按键映射。灵敏度等参数会保留。", "The current preset is Custom; this restores the default button mappings of Preset A. Sensitivity and other settings are kept.")
            : L("当前预设的按键映射会恢复默认，你做过的修改会被覆盖。灵敏度等参数会保留。", "The button mappings of the current preset will be restored to their defaults, overwriting your changes. Sensitivity and other settings are kept.")
        alert.addButton(withTitle: L("重置", "Reset"))
        alert.addButton(withTitle: L("取消", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        updateDraft { c in
            c.activePreset = target
            c.buttons = PresetLibrary.buttons(for: target)
        }
        selectedCombo = nil
        refreshAll()
    }

    @objc private func deleteSelected() {
        guard let m = selectedMapping() else { return }
        let alert = NSAlert()
        let shownName = PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber)
        alert.messageText = L("删除「\(shownName)」的绑定？", "Delete the binding for “\(shownName)”?")
        alert.informativeText = L("删除后这个实体键恢复系统默认行为。之后可以随时用「＋ 录制添加」重新录制。", "After deleting, this physical button returns to its default system behavior. You can record it again anytime with “+ Record & Add”.")
        alert.addButton(withTitle: L("删除", "Delete"))
        alert.addButton(withTitle: L("取消", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let combo = m.effectiveButtons
        selectedCombo = nil
        updateButtons { list in list.removeAll { $0.effectiveButtons == combo } }
    }

    @objc private func actionChanged(_ sender: NSPopUpButton) {
        guard !refreshing, let t = Trigger(rawValue: sender.tag),
              let raw = sender.selectedItem?.representedObject as? String,
              let a = GestureAction(rawValue: raw) else { return }
        if a != .customShortcut && capturingShortcutTrigger == t {
            stopShortcutCapture()
        }
        updateSelected { m in t.set(&m, a) }
        if a == .customShortcut, let m = selectedMapping(), m.shortcut(for: t.slotKey) == nil {
            beginShortcutCapture(for: t)
        }
    }

    // MARK: 自定义快捷键录制

    @objc private func shortcutButtonClicked(_ sender: NSButton) {
        guard let t = Trigger(rawValue: sender.tag) else { return }
        if capturingShortcutTrigger == t {
            stopShortcutCapture()
            refreshEditor()
        } else {
            beginShortcutCapture(for: t)
        }
    }

    private func beginShortcutCapture(for trigger: Trigger) {
        stopShortcutCapture()
        if EventInterceptor.shared.isCapturingButton { EventInterceptor.shared.cancelButtonCapture() }
        capturingShortcutTrigger = trigger
        EventInterceptor.shared.isCapturingShortcut = true
        refreshEditor()
        shortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let activeTrigger = self.capturingShortcutTrigger else { return event }
            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            if event.keyCode == 53 && mods.isEmpty { // Esc 取消录制
                self.stopShortcutCapture()
                self.refreshEditor()
                return nil
            }
            var cgFlags: CGEventFlags = []
            if mods.contains(.command) { cgFlags.insert(.maskCommand) }
            if mods.contains(.control) { cgFlags.insert(.maskControl) }
            if mods.contains(.option) { cgFlags.insert(.maskAlternate) }
            if mods.contains(.shift) { cgFlags.insert(.maskShift) }
            let shortcut = KeyboardShortcutAction(keyCode: Int(event.keyCode), modifiers: cgFlags.rawValue)
            self.stopShortcutCapture()
            self.updateSelected { m in
                m.setShortcut(shortcut, for: activeTrigger.slotKey)
            }
            return nil
        }
    }

    private func stopShortcutCapture() {
        if let mon = shortcutMonitor {
            NSEvent.removeMonitor(mon)
            shortcutMonitor = nil
        }
        capturingShortcutTrigger = nil
        EventInterceptor.shared.isCapturingShortcut = false
    }

    // MARK: 分应用选择器

    private func updateAppScopeButton() {
        if let id = selectedProfileBundleId {
            let info = appDisplayInfo(for: id)
            let name = draftConfig.profile(for: id)?.displayName ?? info.name
            appScopeButton.title = name + "  ▾"
            if let icon = info.icon.copy() as? NSImage {
                icon.size = NSSize(width: 16, height: 16)
                appScopeButton.image = icon
            } else {
                appScopeButton.image = nil
            }
            appScopeHint.stringValue = L("仅对「\(name)」生效（点击「保存」后应用）", "Applies only to “\(name)” (click “Save” to apply)")
        } else {
            appScopeButton.title = L("所有应用程序", "All Applications") + "  ▾"
            appScopeButton.image = nil
            appScopeHint.stringValue = L("默认全局规则（未单独配置的应用均使用此设置）", "Global default for apps without a custom profile")
        }
    }

    @objc private func showAppScopeMenu(_ sender: NSButton) {
        stopShortcutCapture()
        let menu = NSMenu()
        menu.minimumWidth = max(220, sender.bounds.width)

        for profile in draftConfig.appProfiles {
            let info = appDisplayInfo(for: profile.bundleId)
            let title = profile.displayName ?? info.name
            let isSelected = (selectedProfileBundleId == profile.bundleId)
            let item = NSMenuItem()
            item.view = AppProfileMenuItemView(
                title: title,
                icon: info.icon,
                selected: isSelected,
                deletable: true,
                onSelect: { [weak self] in
                    self?.selectedProfileBundleId = profile.bundleId
                    self?.selectedCombo = nil
                    self?.refreshAll()
                },
                onDelete: { [weak self] in
                    self?.deleteAppProfile(bundleId: profile.bundleId)
                }
            )
            menu.addItem(item)
        }

        let allItem = NSMenuItem()
        allItem.view = AppProfileMenuItemView(
            title: L("所有应用程序", "All Applications"),
            icon: nil,
            selected: selectedProfileBundleId == nil,
            deletable: false,
            onSelect: { [weak self] in
                self?.selectedProfileBundleId = nil
                self?.selectedCombo = nil
                self?.refreshAll()
            }
        )
        menu.addItem(allItem)

        menu.addItem(.separator())

        let addItem = NSMenuItem()
        addItem.view = AppProfileMenuItemView(
            title: L("添加应用程序", "Add Application"),
            icon: nil,
            selected: false,
            deletable: false,
            isAddRow: true,
            onSelect: { [weak self] in
                self?.chooseProfileApp()
            }
        )
        menu.addItem(addItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    private func chooseProfileApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = L("添加", "Add")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let bundle = Bundle(url: url),
              let id = bundle.bundleIdentifier, !id.isEmpty else {
            flash(L("无法读取所选应用的标识（Bundle ID）。", "Could not read the selected app's Bundle ID."))
            return
        }
        if id == Bundle.main.bundleIdentifier {
            flash(L("不能添加 TrackballPad 本身。", "Cannot add TrackballPad itself."))
            return
        }
        if let existing = draftConfig.profile(for: id) {
            selectedProfileBundleId = existing.bundleId
            selectedCombo = nil
            refreshAll()
            return
        }
        let info = appDisplayInfo(for: id)
        let newProfile = AppProfile(bundleId: id, displayName: info.name, buttons: draftConfig.buttons)
        updateDraft { c in
            c.appProfiles.append(newProfile)
        }
        selectedProfileBundleId = id
        selectedCombo = nil
        refreshAll()
        flash(L("已为「\(info.name)」创建专属配置，已复制全局按键作为起点。", "Created profile for “\(info.name)” starting from global bindings."))
    }

    private func deleteAppProfile(bundleId: String) {
        updateDraft { c in
            c.appProfiles.removeAll { $0.bundleId == bundleId }
        }
        if selectedProfileBundleId == bundleId {
            selectedProfileBundleId = nil
            selectedCombo = nil
        }
        refreshAll()
    }

    @objc private func stepperChanged() {
        guard !refreshing else { return }
        changeNumber(to: numberStepper.integerValue)
    }

    private func changeNumber(to newNumber: Int) {
        guard let old = selectedCombo, old.count == 1, newNumber >= 1, [newNumber] != old else { refreshEditor(); return }
        if activeButtons.contains(where: { $0.effectiveButtons == [newNumber] }) {
            let alert = NSAlert()
            alert.messageText = L("编号 \(newNumber) 已经有绑定了", "Button \(newNumber) already has a binding")
            alert.informativeText = L("请先删除或修改那个条目，或者换一个编号。", "Delete or change that entry first, or choose a different number.")
            alert.runModal()
            refreshAll()
            return
        }
        selectedCombo = [newNumber]
        updateSelectedCombo(old: old, new: [newNumber])
    }

    private func updateSelectedCombo(old: [Int], new: [Int]) {
        let normalized = Array(Set(new.filter { $0 >= 1 })).sorted()
        guard let first = normalized.first else { return }
        updateButtons { list in
            guard let i = list.firstIndex(where: { $0.effectiveButtons == old }) else { return }
            if normalized.count >= 2 {
                list[i].chordButtons = normalized
                list[i].buttonNumber = first
            } else {
                list[i].chordButtons = []
                list[i].buttonNumber = first
            }
        }
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard !refreshing, let field = obj.object as? NSTextField else { return }
        if field === nameField {
            let text = nameField.stringValue
            // 显示的是内置名称的本地化版本且没有改动时，不要把译文写回配置
            if let m = selectedMapping(), text == PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber) { return }
            updateSelected { $0.label = text }
        } else if field === numberField {
            changeNumber(to: numberField.integerValue)
        } else if field === chordWindowField {
            applyChordWindowFieldValue()
        }
    }

    // MARK: 参数页动作

    @objc private func engineChanged() {
        guard !refreshing, let raw = enginePopup.selectedItem?.representedObject as? String,
              let m = GestureEngineMode(rawValue: raw) else { return }
        updateDraft { $0.gestureEngine = m }
    }

    @objc private func toggleChanged(_ sender: NSButton) {
        let on = sender.state == .on
        if sender === naturalSwitch {
            updateDraft { $0.naturalSwipeDirection = on }
        } else if sender === lockSwitch {
            updateDraft { $0.lockCursorDuringGesture = on }
        }
    }

    @objc private func reverseRotationChanged() {
        let reverse = reverseRotation.state == .on
        updateDraft { c in
            let mag = max(0.1, abs(c.rotationSensitivity))
            c.rotationSensitivity = reverse ? -mag : mag
        }
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        guard let key = sender.identifier?.rawValue else { return }
        var v = sender.doubleValue
        if key == "doubleTap" || key == "chordWindow" || key == "drag" { v = v.rounded() }
        else { v = (v * 20).rounded() / 20 }
        updateDraft { c in
            switch key {
            case "swipe": c.swipeSensitivity = v
            case "zoom": c.zoomSensitivity = v
            case "rotation": c.rotationSensitivity = c.rotationSensitivity < 0 ? -v : v
            case "doubleTap": c.doubleTapIntervalMs = v
            case "chordWindow": c.chordSimultaneousWindowMs = v
            case "drag": c.dragThresholdPx = v
            default: break
            }
        }
        if let (_, valueLabel, unit) = sliders[key] {
            if key == "chordWindow" {
                valueLabel.integerValue = Int(v.rounded())
            } else {
                valueLabel.stringValue = formatValue(v, unit: unit)
            }
        }
    }

    @objc private func openConfigFile() { ConfigManager.shared.openInEditor() }

    @objc private func revealConfigFile() {
        NSWorkspace.shared.activateFileViewerSelecting([ConfigManager.shared.fileURL])
    }

    @objc private func exportConfig() {
        commitPendingTextEdits()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "TrackballPad-config-\(df.string(from: Date())).json"
        panel.prompt = L("导出", "Export")
        panel.title = L("导出自定义配置", "Export Custom Settings")
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let data = try enc.encode(draftConfig)
            try data.write(to: url, options: .atomic)
            flash(L("已导出配置到「\(url.lastPathComponent)」。", "Exported settings to “\(url.lastPathComponent)”."))
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = L("导出失败", "Export Failed")
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = L("导入", "Import")
        panel.title = L("导入自定义配置", "Import Custom Settings")
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let imported = try JSONDecoder().decode(AppConfig.self, from: data)
            stopShortcutCapture()
            if EventInterceptor.shared.isCapturingButton { EventInterceptor.shared.cancelButtonCapture() }
            window?.makeFirstResponder(nil)
            draftConfig = imported
            selectedProfileBundleId = nil
            selectedCombo = nil
            refreshAll()
            flash(L("已导入「\(url.lastPathComponent)」，请确认无误后点击右下角「保存」正式生效。",
                    "Imported “\(url.lastPathComponent)”. Review and click “Save” at the bottom right to apply."))
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = L("导入失败", "Import Failed")
            alert.informativeText = L("所选文件不是有效的 TrackballPad 配置文件。\n\n\(error.localizedDescription)",
                                      "The selected file is not a valid TrackballPad configuration.\n\n\(error.localizedDescription)")
            alert.runModal()
        }
    }

    // MARK: 录制按键

    @objc private func startAddCapture() { beginCapture(.add) }
    @objc private func startRerecordCapture() {
        guard selectedCombo != nil else { return }
        beginCapture(.rerecord)
    }

    private func beginCapture(_ mode: CaptureMode) {
        guard EventInterceptor.shared.isRunning else {
            let alert = NSAlert()
            alert.messageText = L("还不能录制按键", "Can't Record Buttons Yet")
            alert.informativeText = L("按键录制需要辅助功能权限，并且事件拦截已经启动。请在菜单栏中检查「辅助功能权限」。",
                                      "Recording buttons requires Accessibility permission and running event interception. Check “Accessibility” in the menu bar.")
            alert.runModal()
            return
        }
        window?.makeFirstResponder(nil)
        captureMode = mode
        bannerText.stringValue = mode == .add
            ? L("请按下单键或同时按住组合键（如 1+2、1+2+4），全部松开完成录制…（Esc 或「取消」退出）",
                "Press a button or hold a chord (e.g. 1+2, 1+2+4), then release all to finish… (Esc or “Cancel” to exit)")
            : L("请按下要绑定到当前条目的单键或组合键，全部松开完成录制…（Esc 或「取消」退出）",
                "Press a button or hold a chord to assign, then release all to finish… (Esc or “Cancel” to exit)")
        setBannerVisible(true)
        EventInterceptor.shared.beginButtonCapture(completion: { [weak self] combo in
            self?.captureFinished(combo)
        }, onProgress: { [weak self] combo in
            let text = combo.map(String.init).joined(separator: "+")
            self?.bannerText.stringValue = L("正在录制：\(text)（继续按其他键，或全部松开完成）",
                                            "Recording: \(text) (hold more buttons, or release all to finish)")
        }, onCancel: { [weak self] in
            self?.captureMode = .none
            self?.setBannerVisible(false)
        })
    }

    @objc private func cancelCaptureClicked() {
        EventInterceptor.shared.cancelButtonCapture()
    }

    private func setBannerVisible(_ visible: Bool) {
        banner.isHidden = !visible
        bannerHeight.constant = visible ? 40 : 0
        sideAddButton.isEnabled = !visible
        rerecordButton.isEnabled = !visible
    }

    private func captureFinished(_ rawCombo: [Int]) {
        let mode = captureMode
        captureMode = .none
        setBannerVisible(false)
        let combo = Array(Set(rawCombo.filter { $0 >= 1 })).sorted()
        guard let first = combo.first else { return }
        let desc = combo.map(String.init).joined(separator: "+")
        let isChord = combo.count >= 2
        switch mode {
        case .add:
            if activeButtons.contains(where: { $0.effectiveButtons == combo }) {
                selectedCombo = combo
                refreshAll()
                bannerText.stringValue = ""
                flash(L("\(isChord ? "组合键" : "按键") \(desc) 已经在列表中，已为你选中。",
                        "\(isChord ? "Chord" : "Button") \(desc) is already in the list and has been selected."))
            } else {
                selectedCombo = combo
                updateButtons { list in
                    let defaultLabel = isChord ? "组合键 \(desc)" : "按键 \(first)"
                    let shortPress: GestureAction = (!isChord && first <= 2) ? .passthrough : .none
                    list.append(ButtonMapping(buttonNumber: first, chordButtons: isChord ? combo : [], label: defaultLabel, shortPressAction: shortPress))
                }
                flash(L("已添加\(isChord ? "组合键" : "按键") \(desc)，请在右侧为它绑定动作。",
                        "Added \(isChord ? "chord" : "button") \(desc). Assign actions to it on the right."))
            }
        case .rerecord:
            guard let old = selectedCombo else { return }
            if combo == old { return }
            if activeButtons.contains(where: { $0.effectiveButtons == combo }) {
                selectedCombo = combo
                refreshAll()
                flash(L("\(isChord ? "组合键" : "按键") \(desc) 已经有绑定，已切换到那个条目。",
                        "\(isChord ? "Chord" : "Button") \(desc) already has a binding; switched to that entry."))
                return
            }
            selectedCombo = combo
            updateSelectedCombo(old: old, new: combo)
            flash(L("已改为 \(desc)。", "Changed to \(desc)."))
        case .none:
            break
        }
        tabs.selectedSegment = 0
        tabChanged()
    }

    private var flashWork: DispatchWorkItem?
    private func flash(_ text: String) {
        presetHint.stringValue = text
        flashWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refreshAll() }
        flashWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    // MARK: 窗口

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        stopShortcutCapture()
        if EventInterceptor.shared.isCapturingButton { EventInterceptor.shared.cancelButtonCapture() }
        commitPendingTextEdits()
        guard isDirty else { return true }
        let alert = NSAlert()
        alert.messageText = L("有未保存的更改", "You Have Unsaved Changes")
        alert.informativeText = L("设置修改后需要点击「保存」才会正式生效。是否在关闭前保存这些更改？",
                                  "Changes only take effect after clicking “Save”. Would you like to save before closing?")
        alert.addButton(withTitle: L("保存并关闭", "Save & Close"))
        alert.addButton(withTitle: L("放弃更改", "Discard"))
        alert.addButton(withTitle: L("取消", "Cancel"))
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            let saved = draftConfig
            ConfigManager.shared.update { c in c = saved }
            draftConfig = ConfigManager.shared.config
            updateSaveBar()
            return true
        case .alertSecondButtonReturn:
            draftConfig = ConfigManager.shared.config
            updateSaveBar()
            return true
        default:
            return false
        }
    }

    func windowWillClose(_ notification: Notification) {
        stopShortcutCapture()
        if EventInterceptor.shared.isCapturingButton { EventInterceptor.shared.cancelButtonCapture() }
        // 关闭时确保丢弃任何未保存草稿
        draftConfig = ConfigManager.shared.config
        updateSaveBar()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        // 从系统设置授权后切回窗口，立即刷新锁定状态
        if built { refreshAll() }
    }

    func windowDidResignKey(_ notification: Notification) {
        // 切到别的程序时结束文本编辑（仅写入草稿，不直接生效）
        window?.makeFirstResponder(nil)
    }
}
