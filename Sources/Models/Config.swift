import CoreGraphics
import Foundation

// MARK: - 动作标识

/// 可配置的动作（写入 config.json 的字符串值）
enum GestureAction: String, Codable, CaseIterable {
    case none
    case passthrough          // 原样放行（默认左/右/中键行为）
    case customShortcut = "custom_shortcut"  // 自定义键盘快捷键
    case leftClick = "left_click"
    case rightClick = "right_click"
    case middleClick = "middle_click"

    case spacesLeft = "spaces_left"          // 三指：切到左边桌面
    case spacesRight = "spaces_right"        // 三指：切到右边桌面
    case missionControl = "mission_control"  // 三指上滑：调度中心
    case appExpose = "app_expose"            // 三指下滑：当前应用窗口
    case showDesktop = "show_desktop"        // 四指张开：显示桌面
    case launchpad = "launchpad"             // 四指合拢：启动台
    case notificationCenter = "notification_center"

    case back = "back"                       // 双指左右轻扫：后退
    case forward = "forward"                 // 双指左右轻扫：前进
    case zoomIn = "zoom_in"                  // 双指捏合缩放：放大
    case zoomOut = "zoom_out"                // 双指捏合缩放：缩小
    case smartZoom = "smart_zoom"            // 双指轻点两下：智能缩放
    case rotate = "rotate"                   // 双指旋转：按住 + 扭球，连续跟手旋转
    case lookUp = "look_up"                  // 三指轻点：查词典 / 预览链接（Control+Command+D）

    var chineseName: String {
        switch self {
        case .none: return "无"
        case .passthrough: return "默认"
        case .leftClick: return "左键"
        case .rightClick: return "右键"
        case .middleClick: return "中键"
        case .spacesLeft: return "切到左边桌面"
        case .spacesRight: return "切到右边桌面"
        case .missionControl: return "调度中心"
        case .appExpose: return "应用窗口"
        case .showDesktop: return "显示桌面"
        case .launchpad: return "启动台"
        case .notificationCenter: return "通知中心"
        case .back: return "后退"
        case .forward: return "前进"
        case .zoomIn: return "放大"
        case .zoomOut: return "缩小"
        case .smartZoom: return "智能缩放"
        case .rotate: return "旋转"
        case .lookUp: return "查词典 / 预览链接"
        case .customShortcut: return "自定义快捷键…"
        }
    }

    var isClick: Bool {
        switch self {
        case .passthrough, .leftClick, .rightClick, .middleClick: return true
        default: return false
        }
    }
}

// MARK: - 自定义键盘快捷键

struct KeyboardShortcutAction: Codable, Equatable {
    var keyCode: Int
    var modifiers: UInt64

    static let allowedModifierMask: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]

    var cgFlags: CGEventFlags {
        CGEventFlags(rawValue: modifiers).intersection(Self.allowedModifierMask)
    }

    var displayString: String {
        var result = ""
        let flags = cgFlags
        if flags.contains(.maskControl) { result += "⌃" }
        if flags.contains(.maskAlternate) { result += "⌥" }
        if flags.contains(.maskShift) { result += "⇧" }
        if flags.contains(.maskCommand) { result += "⌘" }
        result += Self.keyName(for: keyCode)
        return result
    }

    static func keyName(for code: Int) -> String {
        let map: [Int: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
            11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
            18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7",
            27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
            36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/",
            45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space", 50: "`", 51: "⌫", 53: "Esc",
            64: "F17", 65: ".", 67: "*", 69: "+", 71: "Clear", 75: "/", 76: "↩", 78: "-", 79: "F18",
            80: "F19", 81: "=", 82: "0", 83: "1", 84: "2", 85: "3", 86: "4", 87: "5", 88: "6",
            89: "7", 90: "F20", 91: "8", 92: "9",
            96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11",
            105: "F13", 106: "F16", 107: "F14", 109: "F10", 111: "F12", 113: "F15",
            115: "↖", 116: "⇞", 117: "⌦", 118: "F4", 119: "↘", 120: "F2", 121: "⇟",
            122: "F1", 123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        return map[code] ?? "Key \(code)"
    }
}

// MARK: - 分应用配置

struct AppProfile: Codable, Equatable {
    var bundleId: String
    var displayName: String?
    var buttons: [ButtonMapping]
}

// MARK: - 预设与引擎

enum PresetID: String, Codable, CaseIterable {
    case aFourFingerFull = "A_four_finger_full"
    case bSingleButton = "B_single_button"
    case cDualTopLayered = "C_dual_top_layered"
    case custom = "custom"

    var chineseName: String {
        switch self {
        case .aFourFingerFull: return "方案 A：四键 1/2/3/4 指妙控板全映射（推荐）"
        case .bSingleButton: return "方案 B：单键极简流（右键长按拖动）"
        case .cDualTopLayered: return "方案 C：双上键分层"
        case .custom: return "自定义"
        }
    }
}

enum GestureEngineMode: String, Codable, CaseIterable {
    case nativeSmooth = "native_smooth"
    case shortcutTrigger = "shortcut_trigger"

    var chineseName: String {
        switch self {
        case .nativeSmooth: return "原生跟手动画"
        case .shortcutTrigger: return "快捷键触发"
        }
    }
}

// MARK: - 按键映射

/// buttonNumber 使用 1 起算的编号：1=左键，2=右键，3=中键/按键3，4=按键4，5=按键5
/// 若配置了 2 个及以上组合键，chordButtons 保存排序去重后的全部键号（如 [1, 2, 4]），buttonNumber 保留首键以兼容旧版本。
struct ButtonMapping: Codable, Equatable {
    var buttonNumber: Int
    var chordButtons: [Int]
    var label: String
    var shortPressAction: GestureAction
    var dragUp: GestureAction
    var dragDown: GestureAction
    var dragLeft: GestureAction
    var dragRight: GestureAction
    var dragUpLeft: GestureAction
    var dragUpRight: GestureAction
    var dragDownLeft: GestureAction
    var dragDownRight: GestureAction
    var holdScrollUp: GestureAction
    var holdScrollDown: GestureAction
    /// 短按两下（双击）的动作；为 none 时短按立即触发，不会增加任何延迟
    var doubleTapAction: GestureAction
    /// 各触发槽位对应的自定义键盘快捷键（key 如 "shortPress" / "doubleTap" / "dragLeft"）
    var customShortcuts: [String: KeyboardShortcutAction]?

    init(buttonNumber: Int,
         chordButtons: [Int] = [],
         label: String = "",
         shortPressAction: GestureAction = .passthrough,
         dragUp: GestureAction = .none,
         dragDown: GestureAction = .none,
         dragLeft: GestureAction = .none,
         dragRight: GestureAction = .none,
         dragUpLeft: GestureAction = .none,
         dragUpRight: GestureAction = .none,
         dragDownLeft: GestureAction = .none,
         dragDownRight: GestureAction = .none,
         holdScrollUp: GestureAction = .none,
         holdScrollDown: GestureAction = .none,
         doubleTapAction: GestureAction = .none,
         customShortcuts: [String: KeyboardShortcutAction]? = nil) {
        let normalized = Array(Set(chordButtons.filter { $0 >= 1 })).sorted()
        if normalized.count >= 2 {
            self.chordButtons = normalized
            self.buttonNumber = normalized[0]
        } else {
            self.chordButtons = []
            self.buttonNumber = normalized.first ?? buttonNumber
        }
        self.label = label
        self.shortPressAction = shortPressAction
        self.dragUp = dragUp
        self.dragDown = dragDown
        self.dragLeft = dragLeft
        self.dragRight = dragRight
        self.dragUpLeft = dragUpLeft
        self.dragUpRight = dragUpRight
        self.dragDownLeft = dragDownLeft
        self.dragDownRight = dragDownRight
        self.holdScrollUp = holdScrollUp
        self.holdScrollDown = holdScrollDown
        self.doubleTapAction = doubleTapAction
        self.customShortcuts = (customShortcuts?.isEmpty == true) ? nil : customShortcuts
    }

    func shortcut(for slot: String) -> KeyboardShortcutAction? {
        customShortcuts?[slot]
    }

    mutating func setShortcut(_ shortcut: KeyboardShortcutAction?, for slot: String) {
        if let shortcut = shortcut {
            var dict = customShortcuts ?? [:]
            dict[slot] = shortcut
            customShortcuts = dict
        } else {
            customShortcuts?.removeValue(forKey: slot)
            if customShortcuts?.isEmpty == true { customShortcuts = nil }
        }
    }

    /// 实际生效的按键集合（已排序去重）：单键为 [buttonNumber]，组合键为 chordButtons
    var effectiveButtons: [Int] {
        chordButtons.count >= 2 ? chordButtons : [buttonNumber]
    }

    var isChord: Bool { effectiveButtons.count >= 2 }

    /// 用于显示和比较的键位文本（如 "1+2"、"1+2+4"）
    var comboDescription: String {
        effectiveButtons.map(String.init).joined(separator: "+")
    }

    /// 是否需要拦截这个键（有任何拖动/按住滚动的手势）
    var hasGesture: Bool {
        if [dragUp, dragDown, dragLeft, dragRight, dragUpLeft, dragUpRight, dragDownLeft, dragDownRight, holdScrollUp, holdScrollDown].contains(where: { $0 != .none }) { return true }
        if doubleTapAction != .none { return true }
        // 短按本身是需要我们代发的动作（如查词典）时也要拦截
        return !shortPressAction.isClick && shortPressAction != .none
    }

    enum CodingKeys: String, CodingKey {
        case buttonNumber, chordButtons, label, shortPressAction, dragUp, dragDown, dragLeft, dragRight, dragUpLeft, dragUpRight, dragDownLeft, dragDownRight, holdScrollUp, holdScrollDown
        case doubleTapAction, customShortcuts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedNum = try c.decode(Int.self, forKey: .buttonNumber)
        let rawChord = (try? c.decodeIfPresent([Int].self, forKey: .chordButtons)) ?? []
        let normalized = Array(Set(rawChord.filter { $0 >= 1 })).sorted()
        if normalized.count >= 2 {
            chordButtons = normalized
            buttonNumber = normalized[0]
        } else {
            chordButtons = []
            buttonNumber = normalized.first ?? decodedNum
        }
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        func a(_ k: CodingKeys, _ d: GestureAction) -> GestureAction {
            guard let raw = try? c.decodeIfPresent(String.self, forKey: k), let v = GestureAction(rawValue: raw) else { return d }
            return v
        }
        shortPressAction = a(.shortPressAction, .passthrough)
        dragUp = a(.dragUp, .none)
        dragDown = a(.dragDown, .none)
        dragLeft = a(.dragLeft, .none)
        dragRight = a(.dragRight, .none)
        dragUpLeft = a(.dragUpLeft, .none)
        dragUpRight = a(.dragUpRight, .none)
        dragDownLeft = a(.dragDownLeft, .none)
        dragDownRight = a(.dragDownRight, .none)
        holdScrollUp = a(.holdScrollUp, .none)
        holdScrollDown = a(.holdScrollDown, .none)
        doubleTapAction = a(.doubleTapAction, .none)
        let decodedShortcuts = try? c.decodeIfPresent([String: KeyboardShortcutAction].self, forKey: .customShortcuts)
        customShortcuts = (decodedShortcuts?.isEmpty == true) ? nil : decodedShortcuts
    }
}

// MARK: - 总配置

struct AppConfig: Codable, Equatable {
    var activePreset: PresetID
    var gestureEngine: GestureEngineMode
    var dragThresholdPx: Double
    var swipeSensitivity: Double
    var zoomSensitivity: Double
    var lockCursorDuringGesture: Bool
    var naturalSwipeDirection: Bool
    /// 全屏拖动多少像素约等于完成一次桌面切换（灵敏度的基准）
    var fullSwipeDistancePx: Double
    /// 快捷键模式下，按住扭球累计多少滚动量触发一次缩放
    var scrollTriggerTicks: Double
    /// 判定“短按两下”的最长间隔（毫秒）；只影响配置了 doubleTapAction 的按键
    var doubleTapIntervalMs: Double
    /// 组合键各键之间允许的最大按下时间差（毫秒）；超过即视为顺序按下，不触发组合键
    var chordSimultaneousWindowMs: Double
    /// 双指旋转灵敏度（负数 = 反转旋转方向）
    var rotationSensitivity: Double
    /// 按住某个键向左滚球：左滚动作是“后退”时，从左滚被识别（越过 dragThresholdPx）起持续超过这个毫秒数再松手，
    /// 改为打开通知中心（而不是后退）。更早松手仍然是后退。
    var longLeftSwipeDurationMs: Double
    /// 按键 3 长按读秒进入拖动模式所需的时长（秒），范围 0.3...3.0，默认 0.8
    var threeFingerDragHoldSeconds: Double
    /// 界面语言（system = 跟随系统）
    var language: AppLanguage
    /// 排除的应用 Bundle ID 列表（前台为这些应用时自动暂停手势拦截并原样放行）
    var excludedBundleIds: [String]
    /// 分应用专属按键绑定（前台为对应应用时优先生效；未添加的应用回退到全局 buttons）
    var appProfiles: [AppProfile]
    var buttons: [ButtonMapping]

    static func makeDefault() -> AppConfig {
        var c = AppConfig(
            activePreset: .aFourFingerFull,
            gestureEngine: .nativeSmooth,
            dragThresholdPx: 18.0,
            swipeSensitivity: 1.0,
            zoomSensitivity: 1.0,
            lockCursorDuringGesture: true,
            naturalSwipeDirection: true,
            fullSwipeDistancePx: 320.0,
            scrollTriggerTicks: 3.0,
            doubleTapIntervalMs: 180.0,
            chordSimultaneousWindowMs: 60.0,
            rotationSensitivity: 1.0,
            excludedBundleIds: [],
            appProfiles: [],
            buttons: [])
        c.longLeftSwipeDurationMs = 270.0
        c.threeFingerDragHoldSeconds = 0.8
        c.language = .system
        c.buttons = PresetLibrary.buttons(for: .aFourFingerFull)
        return c
    }

    func profile(for bundleId: String?) -> AppProfile? {
        guard let id = bundleId, !id.isEmpty else { return nil }
        return appProfiles.first { $0.bundleId == id }
    }

    func effectiveButtons(for bundleId: String?) -> [ButtonMapping] {
        if let p = profile(for: bundleId) { return p.buttons }
        return buttons
    }

    func mapping(forButton number: Int, in bundleId: String? = nil) -> ButtonMapping? {
        let list = effectiveButtons(for: bundleId)
        return list.first { !$0.isChord && $0.buttonNumber == number }
    }

    func mapping(forButtons pressed: Set<Int>, in bundleId: String? = nil) -> ButtonMapping? {
        guard pressed.count >= 2 else {
            guard let only = pressed.first else { return nil }
            return mapping(forButton: only, in: bundleId)
        }
        let sorted = pressed.sorted()
        let list = effectiveButtons(for: bundleId)
        return list.first { $0.effectiveButtons == sorted }
    }

    func isAppExcluded(_ bundleId: String?) -> Bool {
        guard let id = bundleId, !id.isEmpty else { return false }
        return excludedBundleIds.contains(id)
    }

    enum CodingKeys: String, CodingKey {
        case activePreset, gestureEngine, dragThresholdPx, swipeSensitivity, zoomSensitivity
        case lockCursorDuringGesture, naturalSwipeDirection, fullSwipeDistancePx, scrollTriggerTicks, buttons
        case doubleTapIntervalMs, chordSimultaneousWindowMs, rotationSensitivity
        case longLeftSwipeDurationMs
        case threeFingerDragHoldSeconds
        case language, excludedBundleIds, appProfiles
    }

    init(activePreset: PresetID, gestureEngine: GestureEngineMode, dragThresholdPx: Double, swipeSensitivity: Double,
         zoomSensitivity: Double, lockCursorDuringGesture: Bool, naturalSwipeDirection: Bool, fullSwipeDistancePx: Double,
         scrollTriggerTicks: Double, doubleTapIntervalMs: Double, chordSimultaneousWindowMs: Double = 60.0, rotationSensitivity: Double,
         excludedBundleIds: [String] = [],
         appProfiles: [AppProfile] = [],
         buttons: [ButtonMapping]) {
        self.activePreset = activePreset
        self.gestureEngine = gestureEngine
        self.dragThresholdPx = dragThresholdPx
        self.swipeSensitivity = swipeSensitivity
        self.zoomSensitivity = zoomSensitivity
        self.lockCursorDuringGesture = lockCursorDuringGesture
        self.naturalSwipeDirection = naturalSwipeDirection
        self.fullSwipeDistancePx = fullSwipeDistancePx
        self.scrollTriggerTicks = scrollTriggerTicks
        self.doubleTapIntervalMs = doubleTapIntervalMs
        self.chordSimultaneousWindowMs = chordSimultaneousWindowMs
        self.rotationSensitivity = rotationSensitivity
        self.longLeftSwipeDurationMs = 270.0
        self.threeFingerDragHoldSeconds = 0.8
        self.language = .system
        self.excludedBundleIds = excludedBundleIds
        self.appProfiles = appProfiles
        self.buttons = buttons
    }

    init(from decoder: Decoder) throws {
        let d = AppConfig.makeDefault()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        activePreset = (try? c.decodeIfPresent(PresetID.self, forKey: .activePreset)) ?? d.activePreset
        gestureEngine = (try? c.decodeIfPresent(GestureEngineMode.self, forKey: .gestureEngine)) ?? d.gestureEngine
        dragThresholdPx = (try? c.decodeIfPresent(Double.self, forKey: .dragThresholdPx)) ?? d.dragThresholdPx
        swipeSensitivity = (try? c.decodeIfPresent(Double.self, forKey: .swipeSensitivity)) ?? d.swipeSensitivity
        zoomSensitivity = (try? c.decodeIfPresent(Double.self, forKey: .zoomSensitivity)) ?? d.zoomSensitivity
        lockCursorDuringGesture = (try? c.decodeIfPresent(Bool.self, forKey: .lockCursorDuringGesture)) ?? d.lockCursorDuringGesture
        naturalSwipeDirection = (try? c.decodeIfPresent(Bool.self, forKey: .naturalSwipeDirection)) ?? d.naturalSwipeDirection
        fullSwipeDistancePx = (try? c.decodeIfPresent(Double.self, forKey: .fullSwipeDistancePx)) ?? d.fullSwipeDistancePx
        scrollTriggerTicks = (try? c.decodeIfPresent(Double.self, forKey: .scrollTriggerTicks)) ?? d.scrollTriggerTicks
        doubleTapIntervalMs = (try? c.decodeIfPresent(Double.self, forKey: .doubleTapIntervalMs)) ?? d.doubleTapIntervalMs
        chordSimultaneousWindowMs = (try? c.decodeIfPresent(Double.self, forKey: .chordSimultaneousWindowMs)) ?? d.chordSimultaneousWindowMs
        rotationSensitivity = (try? c.decodeIfPresent(Double.self, forKey: .rotationSensitivity)) ?? d.rotationSensitivity
        longLeftSwipeDurationMs = (try? c.decodeIfPresent(Double.self, forKey: .longLeftSwipeDurationMs)) ?? 270.0
        threeFingerDragHoldSeconds = (try? c.decodeIfPresent(Double.self, forKey: .threeFingerDragHoldSeconds)) ?? 0.8
        language = (try? c.decodeIfPresent(AppLanguage.self, forKey: .language)) ?? .system
        let rawExcluded = (try? c.decodeIfPresent([String].self, forKey: .excludedBundleIds)) ?? []
        var seen = Set<String>()
        excludedBundleIds = rawExcluded.compactMap { raw in
            let id = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, seen.insert(id).inserted else { return nil }
            return id
        }
        let rawProfiles = (try? c.decodeIfPresent([AppProfile].self, forKey: .appProfiles)) ?? []
        var seenProfiles = Set<String>()
        appProfiles = rawProfiles.compactMap { p in
            let id = p.bundleId.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, seenProfiles.insert(id).inserted else { return nil }
            return AppProfile(bundleId: id, displayName: p.displayName, buttons: p.buttons)
        }
        buttons = (try? c.decodeIfPresent([ButtonMapping].self, forKey: .buttons)) ?? PresetLibrary.buttons(for: activePreset)
        if buttons.isEmpty { buttons = PresetLibrary.buttons(for: .aFourFingerFull) }
    }
}
