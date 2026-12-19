import AppKit

// MARK: - 触发方式（对应 ButtonMapping 的 8 个动作字段）

private enum Trigger: Int, CaseIterable {
    case shortPress, doubleTap, dragUp, dragDown, dragLeft, dragRight, holdScrollUp, holdScrollDown

    var title: String {
        switch self {
        case .shortPress: return L("短按（轻点）", "Short Press (Tap)")
        case .doubleTap: return L("快速双击", "Double Tap")
        case .dragUp: return L("按住 + 向上滚球", "Hold + Roll Up")
        case .dragDown: return L("按住 + 向下滚球", "Hold + Roll Down")
        case .dragLeft: return L("按住 + 向左滚球", "Hold + Roll Left")
        case .dragRight: return L("按住 + 向右滚球", "Hold + Roll Right")
        case .holdScrollUp: return L("按住 + 向上滚动 / 扭球", "Hold + Scroll Up / Twist")
        case .holdScrollDown: return L("按住 + 向下滚动 / 扭球", "Hold + Scroll Down / Twist")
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

/// 圆角徽章「键 N」
private final class BadgeView: NSView {
    private let text = NSTextField(labelWithString: "")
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
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 42),
            heightAnchor.constraint(equalToConstant: 24),
            text.centerXAnchor.constraint(equalTo: centerXAnchor),
            text.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ n: Int) { text.stringValue = L("键 \(n)", "Btn \(n)") }
    override func updateLayer() {
        layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
    }
    override var wantsUpdateLayer: Bool { true }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - 「按键绑定与设置」窗口

/// 通用的可视化按键绑定与设置窗口：录制任意按键编号、用下拉菜单绑定手势、调节灵敏度。
/// 窗口内的修改先保存在草稿里，点右上角「保存」才写入 config.json 并生效；
/// 未保存就关闭窗口或退出程序时，草稿丢弃，保持上一次保存的配置。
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
        window?.title = L("TrackballPad · 按键绑定与设置", "TrackballPad · Key Binding & Settings")
        for (l, zh, en) in localizedLabels { l.stringValue = L(zh, en) }
        for (b, zh, en) in localizedButtons { b.title = L(zh, en) }
        for (t, l) in triggerLabels { l.stringValue = t.title }
        for (_, (tl, tzh, ten, hl, hzh, hen)) in sliderLabels {
            tl.stringValue = L(tzh, ten)
            hl.stringValue = L(hzh, hen)
        }
        tabs.setLabel(L("按键绑定", "Key Bindings"), forSegment: 0)
        tabs.setLabel(L("手势与灵敏度", "Gestures & Sensitivity"), forSegment: 1)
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
    }

    // 顶部
    private let presetPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let presetHint = label("", size: 11, color: .secondaryLabelColor)
    private let banner = NSView()
    private let bannerText = label("请按下轨迹球上的任意实体键…（按 Esc 或点「取消」退出）", size: 13, weight: .medium)
    private var bannerHeight: NSLayoutConstraint!
    private let tabs = NSSegmentedControl(labels: ["按键绑定", "手势与灵敏度"], trackingMode: .selectOne, target: nil, action: nil)
    private let bindingsPane = NSView()
    private let paramsPane = NSView()

    // 左栏
    private let table = NSTableView()
    private let removeButton = NSButton(title: "－ 删除", target: nil, action: nil)
    private let sideAddButton = NSButton(title: "＋ 录制添加", target: nil, action: nil)

    // 右栏编辑器
    private let editorBadge = BadgeView()
    private let nameField = NSTextField()
    private let numberField = NSTextField()
    private let numberStepper = NSStepper()
    private let rerecordButton = NSButton(title: "重新录制键号", target: nil, action: nil)
    private let duplicateWarning = label("", size: 11, color: .systemOrange)
    private var actionPopups: [Trigger: NSPopUpButton] = [:]
    private let editorContainer = NSView()
    private let emptyHint = label("", size: 13, color: .secondaryLabelColor)

    // 参数页
    private let enginePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let naturalSwitch = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let lockSwitch = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let reverseRotation = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private var sliders: [String: (NSSlider, NSTextField, String)] = [:]
    /// 向左长滚打开通知中心的持续时间：拖动拉条只改界面，点「保存」才写入并生效
    private let longLeftSlider = NSSlider(value: 270, minValue: 200, maxValue: 1500, target: nil, action: nil)
    private let longLeftValue = label("", size: 12, color: .secondaryLabelColor)
    /// 三指拖移读秒（按键 3 长按进入拖动模式的时长，秒）：同样只改草稿，点「保存」才写入并生效
    private let dragHoldSlider = NSSlider(value: 0.8, minValue: 0.3, maxValue: 3.0, target: nil, action: nil)
    private let dragHoldValue = label("", size: 12, color: .secondaryLabelColor)
    /// 窗口级「保存」按钮（右上角，与左侧预设按钮同一行），两个标签页都显示
    private let saveButton = NSButton(title: "", target: nil, action: nil)
    private let saveStatus = label("", size: 11, color: .secondaryLabelColor)
    /// 窗口内尚未保存的草稿；nil 表示窗口未打开。所有窗口内修改只改草稿，点「保存」才写入
    private var draft: AppConfig?

    /// 当前选中的按键编号
    private var selectedNumber: Int?
    private var refreshing = false
    private var captureMode: CaptureMode = .none
    private enum CaptureMode { case none, add, rerecord }

    private var savedConfig: AppConfig { ConfigManager.shared.config }
    /// 窗口显示的是草稿（未打开窗口时为已保存配置）
    private var config: AppConfig { draft ?? ConfigManager.shared.config }
    private var isDirty: Bool {
        guard var d = draft else { return false }
        var s = savedConfig
        d.language = s.language
        s.language = d.language
        return d != s
    }

    /// 修改草稿（不写入 config.json，不影响正在运行的手势）
    private func editDraft(_ mutate: (inout AppConfig) -> Void) {
        var d = draft ?? savedConfig
        mutate(&d)
        draft = d
        refreshAll()
    }

    private func updateSaveStatus() {
        if isDirty {
            saveStatus.stringValue = L("有未保存的修改", "Unsaved changes")
            saveStatus.textColor = .systemOrange
        } else if saveStatus.stringValue == L("已保存并生效", "Saved and applied") {
            saveStatus.textColor = .secondaryLabelColor
        } else {
            saveStatus.stringValue = ""
        }
    }

    /// 把名称输入框里尚未结束编辑的文字写进草稿
    private func commitPendingName() {
        guard let n = selectedNumber, nameField.currentEditor() != nil,
              let m = config.buttons.first(where: { $0.buttonNumber == n }) else { return }
        let text = nameField.stringValue
        if PresetLibrary.displayLabel(m.label, buttonNumber: n) == text { return }
        var d = draft ?? savedConfig
        if let i = d.buttons.firstIndex(where: { $0.buttonNumber == n }) {
            d.buttons[i].label = text
            d.activePreset = .custom
        }
        draft = d
    }

    @objc private func saveClicked() {
        window?.makeFirstResponder(nil)
        commitPendingName()
        guard var d = draft else { return }
        d.language = savedConfig.language
        let toSave = d
        // 写入 config.json 并通知运行中的程序，立即生效，无需「重新加载配置」
        ConfigManager.shared.update { $0 = toSave }
        draft = savedConfig
        refreshAll()
        saveStatus.stringValue = L("已保存并生效", "Saved and applied")
        saveStatus.textColor = .secondaryLabelColor
    }

    /// 丢弃未保存的草稿（关闭窗口时）
    private func discardDraft() {
        draft = nil
        saveStatus.stringValue = ""
    }
    private var buttons: [ButtonMapping] { config.buttons.sorted { $0.buttonNumber < $1.buttonNumber } }

    private override init() { super.init() }

    // MARK: 显示

    func show() {
        if !built { build() }
        if draft == nil || window?.isVisible != true { draft = savedConfig; saveStatus.stringValue = "" }
        refreshAll()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    // MARK: 构建界面

    private func build() {
        built = true
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable],
                         backing: .buffered, defer: false)
        w.title = L("TrackballPad · 按键绑定与设置", "TrackballPad · Key Binding & Settings")
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 680, height: 500)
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

        let resetButton = locButton(NSButton(title: "", target: self, action: #selector(resetPreset)), "重置为预设默认", "Reset to Preset Defaults")
        resetButton.bezelStyle = .rounded

        _ = locButton(saveButton, "保存", "Save")
        saveButton.bezelStyle = .rounded
        saveButton.target = self
        saveButton.action = #selector(saveClicked)
        let topRow = hstack([loc("预设方案", "Preset", weight: .medium), presetPopup, resetButton, spacer(), saveStatus, saveButton], spacing: 8)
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
        let cancelCapture = locButton(NSButton(title: "", target: self, action: #selector(cancelCaptureClicked)), "取消", "Cancel")
        cancelCapture.bezelStyle = .rounded
        let bannerRow = hstack([dot, bannerText, spacer(), cancelCapture])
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

        let root = vstack([topRow, hintRow, banner, hstack([tabs]), bindingsPane, paramsPane], spacing: 10)
        root.alignment = .leading
        root.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            root.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
            topRow.widthAnchor.constraint(equalTo: root.widthAnchor),
            banner.widthAnchor.constraint(equalTo: root.widthAnchor),
            bindingsPane.widthAnchor.constraint(equalTo: root.widthAnchor),
            paramsPane.widthAnchor.constraint(equalTo: root.widthAnchor),
        ])
        paramsPane.isHidden = true
        bindingsPane.setContentHuggingPriority(.init(1), for: .vertical)
        paramsPane.setContentHuggingPriority(.init(1), for: .vertical)

        // 录制时：左键点在本窗口内（例如「取消」）照常交给界面
        EventInterceptor.shared.captureShouldPassLeftClick = { [weak self] cgPoint in
            guard let self, let w = self.window, w.isVisible else { return false }
            let appKitPoint = Self.appKitPoint(fromCG: cgPoint)
            if w.frame.contains(appKitPoint) { return true }
            // 弹出的下拉菜单等本程序的其他窗口
            return NSApp.windows.contains { $0 !== w && $0.isVisible && $0.frame.contains(appKitPoint) }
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

        let header = hstack([editorBadge, loc("名称", "Name"), nameField], spacing: 8)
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
            popup.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true
            actionPopups[t] = popup
            grid.addRow(with: [title, popup])
        }

        let note = loc("修改后需点右上角「保存」才会保存并生效；未保存就关闭窗口会恢复原样。下拉选「无」表示该操作不触发任何动作。",
                       "Changes apply only after you click Save at the top right; closing the window without saving reverts them. Choose “None” to make an action do nothing.", size: 11, color: .secondaryLabelColor)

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

        let split = hstack([left, editorContainer], spacing: 14)
        split.alignment = .top
        split.translatesAutoresizingMaskIntoConstraints = false
        bindingsPane.addSubview(split)
        NSLayoutConstraint.activate([
            split.topAnchor.constraint(equalTo: bindingsPane.topAnchor),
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
            return trigger == .shortPress || trigger == .doubleTap ? L("默认（原样点击）", "Default (Pass-Through Click)") : L("默认", "Default")
        case .none:
            return trigger == .shortPress ? L("无（吞掉，不响应）", "None (Ignore)") : L("无", "None")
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

        let openConfig = locButton(NSButton(title: "", target: self, action: #selector(openConfigFile)), "在编辑器中打开 config.json…", "Open config.json in Editor…")
        openConfig.bezelStyle = .rounded
        let reveal = locButton(NSButton(title: "", target: self, action: #selector(revealConfigFile)), "在访达中显示", "Show in Finder")
        reveal.bezelStyle = .rounded

        longLeftSlider.target = self
        longLeftSlider.action = #selector(longLeftSliderChanged(_:))
        longLeftSlider.isContinuous = true
        longLeftSlider.translatesAutoresizingMaskIntoConstraints = false
        longLeftSlider.widthAnchor.constraint(equalToConstant: 260).isActive = true
        longLeftValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        longLeftValue.translatesAutoresizingMaskIntoConstraints = false
        longLeftValue.widthAnchor.constraint(equalToConstant: 64).isActive = true
        let longLeftTitle = loc("向左长滚打开通知中心的持续时间", "Hold time for long left roll to open Notification Center")
        longLeftTitle.translatesAutoresizingMaskIntoConstraints = false
        longLeftTitle.widthAnchor.constraint(equalToConstant: 130).isActive = true
        longLeftTitle.maximumNumberOfLines = 3
        longLeftTitle.lineBreakMode = .byWordWrapping
        let longLeftHint = loc("按住按键 2 向左滚球，从识别为左滚起持续达到此时长再松手 = 通知中心；更早松手 = 后退。拖动后点窗口右上角「保存」生效。",
                               "Hold button 2 and roll left: release after this time = Notification Center; release earlier = Back. Click Save at the top right to apply.",
                               size: 11, color: .tertiaryLabelColor)
        longLeftHint.maximumNumberOfLines = 3
        longLeftHint.lineBreakMode = .byWordWrapping

        dragHoldSlider.target = self
        dragHoldSlider.action = #selector(dragHoldSliderChanged(_:))
        dragHoldSlider.isContinuous = true
        dragHoldSlider.translatesAutoresizingMaskIntoConstraints = false
        dragHoldSlider.widthAnchor.constraint(equalToConstant: 260).isActive = true
        dragHoldValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        dragHoldValue.translatesAutoresizingMaskIntoConstraints = false
        dragHoldValue.widthAnchor.constraint(equalToConstant: 64).isActive = true
        let dragHoldTitle = loc("三指拖移读秒", "Three-Finger Drag Hold Time")
        dragHoldTitle.translatesAutoresizingMaskIntoConstraints = false
        dragHoldTitle.widthAnchor.constraint(equalToConstant: 130).isActive = true
        dragHoldTitle.maximumNumberOfLines = 3
        dragHoldTitle.lineBreakMode = .byWordWrapping
        let dragHoldHint = loc("按住按键 3 且滚球不动，指针旁的圆圈读满此时长后进入拖动模式；进入后不用再按住按键 3，拖动模式会一直保持，直接滚球即可拖动，再按一下按键 3 放下并退出。读满前松开 = 短按，读满前滚球 = 原来的滑动手势。拖动后点窗口右上角「保存」生效。",
                               "Hold button 3 with the ball still: when the ring beside the pointer fills after this time, drag mode starts. After that you don't need to keep holding button 3: drag mode stays on, roll the ball to drag, and press button 3 again to drop and exit. Release before it fills = short press; roll before it fills = the usual swipe. Click Save at the top right to apply.",
                               size: 11, color: .tertiaryLabelColor)
        dragHoldHint.maximumNumberOfLines = 4
        dragHoldHint.lineBreakMode = .byWordWrapping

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
            sliderRow("drag", title: ("拖拽触发阈值", "Drag Threshold"), min: 8, max: 40, unit: "px", hint: ("滚球移动超过此距离才算拖动", "Rolling farther than this counts as a drag")),
            hstack([longLeftTitle, longLeftSlider, longLeftValue], spacing: 8),
            hstack([spacerView(130), longLeftHint], spacing: 8),
            hstack([dragHoldTitle, dragHoldSlider, dragHoldValue], spacing: 8),
            hstack([spacerView(130), dragHoldHint], spacing: 8),
            separator(),
            hstack([openConfig, reveal, loc("高级用户可直接编辑配置文件", "Advanced users can edit the config file directly", size: 11, color: .secondaryLabelColor)]),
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

    // MARK: 刷新

    /// 配置变化（本窗口修改、菜单切换预设或外部编辑 config.json）后刷新
    func configDidChange() {
        guard built, window?.isVisible == true else { return }
        // 外部改动（菜单切换预设、手动编辑 config.json）：没有未保存修改时同步草稿
        if draft == nil || !isDirty { draft = savedConfig }
        refreshAll()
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

        // 列表
        let list = buttons
        if selectedNumber == nil || !list.contains(where: { $0.buttonNumber == selectedNumber }) {
            selectedNumber = list.first?.buttonNumber
        }
        table.reloadData()
        if let n = selectedNumber, let row = list.firstIndex(where: { $0.buttonNumber == n }) {
            table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        }
        removeButton.isEnabled = selectedNumber != nil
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
        setSlider("drag", c.dragThresholdPx)
        longLeftSlider.doubleValue = c.longLeftSwipeDurationMs
        longLeftValue.stringValue = "\(Int(c.longLeftSwipeDurationMs.rounded())) ms"
        dragHoldSlider.doubleValue = Self.clampDragHold(c.threeFingerDragHoldSeconds)
        dragHoldValue.stringValue = String(format: "%.1f s", Self.clampDragHold(c.threeFingerDragHoldSeconds))
        updateSaveStatus()
    }

    @objc private func longLeftSliderChanged(_ sender: NSSlider) {
        let v = (sender.doubleValue / 10).rounded() * 10
        sender.doubleValue = v
        var d = draft ?? savedConfig
        d.longLeftSwipeDurationMs = v
        draft = d
        longLeftValue.stringValue = "\(Int(v)) ms"
        saveStatus.stringValue = ""
        updateSaveStatus()
    }

    private static func clampDragHold(_ v: Double) -> Double {
        v.isFinite ? min(3.0, max(0.3, v)) : 0.8
    }

    @objc private func dragHoldSliderChanged(_ sender: NSSlider) {
        let v = (sender.doubleValue * 10).rounded() / 10
        sender.doubleValue = v
        var d = draft ?? savedConfig
        d.threeFingerDragHoldSeconds = v
        draft = d
        dragHoldValue.stringValue = String(format: "%.1f s", v)
        saveStatus.stringValue = ""
        updateSaveStatus()
    }

    private func setSlider(_ key: String, _ value: Double) {
        guard let (s, v, unit) = sliders[key] else { return }
        s.doubleValue = value
        v.stringValue = formatValue(value, unit: unit)
    }

    private func formatValue(_ v: Double, unit: String) -> String {
        unit == "×" ? String(format: "%.2f ×", v) : "\(Int(v.rounded())) \(unit)"
    }

    private func selectedMapping() -> ButtonMapping? {
        guard let n = selectedNumber else { return nil }
        return config.buttons.first { $0.buttonNumber == n }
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
        editorBadge.set(m.buttonNumber)
        if nameField.currentEditor() == nil { nameField.stringValue = PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber) }
        if numberField.currentEditor() == nil { numberField.integerValue = m.buttonNumber }
        numberStepper.integerValue = m.buttonNumber
        let dup = config.buttons.filter { $0.buttonNumber == m.buttonNumber }.count > 1
        duplicateWarning.stringValue = dup ? L("⚠︎ 有多个条目使用了编号 \(m.buttonNumber)，只有第一个会生效。", "⚠︎ More than one entry uses number \(m.buttonNumber); only the first one takes effect.") : ""
        for t in Trigger.allCases {
            guard let p = actionPopups[t] else { continue }
            let a = t.get(m)
            if let idx = p.itemArray.firstIndex(where: { ($0.representedObject as? String) == a.rawValue }) {
                p.selectItem(at: idx)
            }
        }
    }

    private func summary(for m: ButtonMapping) -> String {
        let acts = Trigger.allCases.map { $0.get(m) }.filter { $0 != .none && $0 != .passthrough }
        var names: [String] = []
        for a in acts where !names.contains(a.displayName) { names.append(a.displayName) }
        if names.isEmpty {
            return m.shortPressAction == .passthrough ? L("默认点击", "Default Click") : L("未绑定手势", "No Gestures")
        }
        return names.prefix(3).joined(separator: " · ") + (names.count > 3 ? " …" : "")
    }

    // MARK: 表格

    func numberOfRows(in tableView: NSTableView) -> Int { buttons.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let list = buttons
        guard row < list.count else { return nil }
        let m = list[row]
        let badge = BadgeView()
        badge.set(m.buttonNumber)
        let name = label(PresetLibrary.displayLabel(m.label, buttonNumber: m.buttonNumber), size: 13, weight: .medium)
        name.lineBreakMode = .byTruncatingTail
        let sub = label(summary(for: m), size: 11, color: .secondaryLabelColor)
        sub.lineBreakMode = .byTruncatingTail
        let text = vstack([name, sub], spacing: 2)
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
        guard !refreshing else { return }
        let list = buttons
        let row = table.selectedRow
        guard row >= 0, row < list.count else { return }
        selectedNumber = list[row].buttonNumber
        window?.makeFirstResponder(nil)
        refreshing = true
        refreshEditor()
        refreshing = false
        removeButton.isEnabled = true
    }

    // MARK: 配置写入

    /// 修改按键映射并标记为自定义
    private func updateButtons(_ mutate: (inout [ButtonMapping]) -> Void) {
        editDraft { c in
            let before = c.buttons
            mutate(&c.buttons)
            if c.buttons != before { c.activePreset = .custom }
        }
        refreshAll()
    }

    private func updateSelected(_ mutate: (inout ButtonMapping) -> Void) {
        guard let n = selectedNumber else { return }
        updateButtons { list in
            guard let i = list.firstIndex(where: { $0.buttonNumber == n }) else { return }
            mutate(&list[i])
        }
    }

    // MARK: 动作

    @objc private func tabChanged() {
        let showBindings = tabs.selectedSegment == 0
        bindingsPane.isHidden = !showBindings
        paramsPane.isHidden = showBindings
    }

    @objc private func presetChanged() {
        guard !refreshing, let raw = presetPopup.selectedItem?.representedObject as? String,
              let p = PresetID(rawValue: raw) else { return }
        if p == config.activePreset { refreshAll(); return }
        if p == .custom {
            // 切换为自定义：保留当前按键作为起点
            editDraft { $0.activePreset = .custom }
            return
        }
        let alert = NSAlert()
        alert.messageText = L("切换到\(p.shortDisplayName)？", "Switch to \(p.shortDisplayName)?")
        alert.informativeText = L("这会用该预设替换当前的全部按键映射。灵敏度等参数会保留。", "This replaces all current button mappings with this preset. Sensitivity and other settings are kept.")
        alert.addButton(withTitle: L("切换", "Switch"))
        alert.addButton(withTitle: L("取消", "Cancel"))
        if alert.runModal() == .alertFirstButtonReturn {
            editDraft { c in
                c.activePreset = p
                c.buttons = PresetLibrary.buttons(for: p)
            }
            selectedNumber = nil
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
        editDraft { c in
            c.activePreset = target
            c.buttons = PresetLibrary.buttons(for: target)
        }
        selectedNumber = nil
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
        let n = m.buttonNumber
        selectedNumber = nil
        updateButtons { list in list.removeAll { $0.buttonNumber == n } }
    }

    @objc private func actionChanged(_ sender: NSPopUpButton) {
        guard !refreshing, let t = Trigger(rawValue: sender.tag),
              let raw = sender.selectedItem?.representedObject as? String,
              let a = GestureAction(rawValue: raw) else { return }
        updateSelected { m in t.set(&m, a) }
    }

    @objc private func stepperChanged() {
        guard !refreshing else { return }
        changeNumber(to: numberStepper.integerValue)
    }

    private func changeNumber(to newNumber: Int) {
        guard let old = selectedNumber, newNumber >= 1, newNumber != old else { refreshEditor(); return }
        if config.buttons.contains(where: { $0.buttonNumber == newNumber }) {
            let alert = NSAlert()
            alert.messageText = L("编号 \(newNumber) 已经有绑定了", "Button \(newNumber) already has a binding")
            alert.informativeText = L("请先删除或修改那个条目，或者换一个编号。", "Delete or change that entry first, or choose a different number.")
            alert.runModal()
            refreshAll()
            return
        }
        selectedNumber = newNumber
        updateSelectedNumber(old: old, new: newNumber)
    }

    private func updateSelectedNumber(old: Int, new: Int) {
        updateButtons { list in
            guard let i = list.firstIndex(where: { $0.buttonNumber == old }) else { return }
            list[i].buttonNumber = new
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
        }
    }

    // MARK: 参数页动作

    @objc private func engineChanged() {
        guard !refreshing, let raw = enginePopup.selectedItem?.representedObject as? String,
              let m = GestureEngineMode(rawValue: raw) else { return }
        editDraft { $0.gestureEngine = m }
    }

    @objc private func toggleChanged(_ sender: NSButton) {
        let on = sender.state == .on
        if sender === naturalSwitch {
            editDraft { $0.naturalSwipeDirection = on }
        } else if sender === lockSwitch {
            editDraft { $0.lockCursorDuringGesture = on }
        }
    }

    @objc private func reverseRotationChanged() {
        let reverse = reverseRotation.state == .on
        editDraft { c in
            let mag = max(0.1, abs(c.rotationSensitivity))
            c.rotationSensitivity = reverse ? -mag : mag
        }
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        guard let key = sender.identifier?.rawValue else { return }
        var v = sender.doubleValue
        if key == "doubleTap" || key == "drag" { v = v.rounded() }
        else { v = (v * 20).rounded() / 20 }
        editDraft { c in
            switch key {
            case "swipe": c.swipeSensitivity = v
            case "zoom": c.zoomSensitivity = v
            case "rotation": c.rotationSensitivity = c.rotationSensitivity < 0 ? -v : v
            case "doubleTap": c.doubleTapIntervalMs = v
            case "drag": c.dragThresholdPx = v
            default: break
            }
        }
        if let (_, valueLabel, unit) = sliders[key] { valueLabel.stringValue = formatValue(v, unit: unit) }
    }

    @objc private func openConfigFile() { ConfigManager.shared.openInEditor() }

    @objc private func revealConfigFile() {
        NSWorkspace.shared.activateFileViewerSelecting([ConfigManager.shared.fileURL])
    }

    // MARK: 录制按键

    @objc private func startAddCapture() { beginCapture(.add) }
    @objc private func startRerecordCapture() {
        guard selectedNumber != nil else { return }
        beginCapture(.rerecord)
    }

    private func beginCapture(_ mode: CaptureMode) {
        guard EventInterceptor.shared.isRunning else {
            let alert = NSAlert()
            alert.messageText = L("还不能录制按键", "Can't Record Buttons Yet")
            alert.informativeText = L("按键录制需要辅助功能权限，并且事件拦截已经启动。请在菜单栏中检查「辅助功能权限」。\n\n你也可以直接在「实体按键编号」里手动输入编号。",
                                      "Recording buttons requires Accessibility permission and running event interception. Check “Accessibility” in the menu bar.\n\nYou can also type the number directly into “Physical Button Number”.")
            alert.runModal()
            return
        }
        window?.makeFirstResponder(nil)
        captureMode = mode
        bannerText.stringValue = mode == .add
            ? L("请按下轨迹球上要添加的实体键…（按 Esc 或点「取消」退出；左键请在本窗口以外点击）",
                "Press the physical button on your trackball to add… (press Esc or click “Cancel” to exit; to record the left button, click outside this window)")
            : L("请按下要绑定到当前条目的实体键…（按 Esc 或点「取消」退出）",
                "Press the physical button to assign to this entry… (press Esc or click “Cancel” to exit)")
        setBannerVisible(true)
        EventInterceptor.shared.beginButtonCapture(completion: { [weak self] n in
            self?.captureFinished(n)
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

    private func captureFinished(_ n: Int) {
        let mode = captureMode
        captureMode = .none
        setBannerVisible(false)
        switch mode {
        case .add:
            if config.buttons.contains(where: { $0.buttonNumber == n }) {
                selectedNumber = n
                refreshAll()
                bannerText.stringValue = ""
                flash(L("按键 \(n) 已经在列表中，已为你选中。", "Button \(n) is already in the list and has been selected."))
            } else {
                selectedNumber = n
                updateButtons { list in
                    list.append(ButtonMapping(buttonNumber: n, label: "按键 \(n)", shortPressAction: n <= 2 ? .passthrough : .none))
                }
                flash(L("已添加按键 \(n)，请在右侧为它绑定动作。", "Added Button \(n). Assign actions to it on the right."))
            }
        case .rerecord:
            guard let old = selectedNumber else { return }
            if n == old { return }
            if config.buttons.contains(where: { $0.buttonNumber == n }) {
                selectedNumber = n
                refreshAll()
                flash(L("按键 \(n) 已经有绑定，已切换到那个条目。", "Button \(n) already has a binding; switched to that entry."))
                return
            }
            selectedNumber = n
            updateSelectedNumber(old: old, new: n)
            flash(L("已把键号改为 \(n)。", "Changed the button number to \(n)."))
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

    func windowWillClose(_ notification: Notification) {
        if EventInterceptor.shared.isCapturingButton { EventInterceptor.shared.cancelButtonCapture() }
        // 关闭窗口时丢弃未保存的修改：草稿从未写入，已保存配置和运行中的手势保持原样
        window?.makeFirstResponder(nil)
        discardDraft()
    }

    func windowDidResignKey(_ notification: Notification) {
        // 切到别的程序时，结束文本编辑以保存
        window?.makeFirstResponder(nil)
    }
}
