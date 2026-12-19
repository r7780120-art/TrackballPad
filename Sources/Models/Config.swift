import Foundation

// MARK: - 动作标识

/// 可配置的动作（写入 config.json 的字符串值）
enum GestureAction: String, Codable, CaseIterable {
    case none
    case passthrough          // 原样放行（默认左/右/中键行为）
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
        }
    }

    var isClick: Bool {
        switch self {
        case .passthrough, .leftClick, .rightClick, .middleClick: return true
        default: return false
        }
    }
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
struct ButtonMapping: Codable, Equatable {
    var buttonNumber: Int
    var label: String
    var shortPressAction: GestureAction
    var dragUp: GestureAction
    var dragDown: GestureAction
    var dragLeft: GestureAction
    var dragRight: GestureAction
    var holdScrollUp: GestureAction
    var holdScrollDown: GestureAction
    /// 短按两下（双击）的动作；为 none 时短按立即触发，不会增加任何延迟
    var doubleTapAction: GestureAction

    init(buttonNumber: Int,
         label: String = "",
         shortPressAction: GestureAction = .passthrough,
         dragUp: GestureAction = .none,
         dragDown: GestureAction = .none,
         dragLeft: GestureAction = .none,
         dragRight: GestureAction = .none,
         holdScrollUp: GestureAction = .none,
         holdScrollDown: GestureAction = .none,
         doubleTapAction: GestureAction = .none) {
        self.buttonNumber = buttonNumber
        self.label = label
        self.shortPressAction = shortPressAction
        self.dragUp = dragUp
        self.dragDown = dragDown
        self.dragLeft = dragLeft
        self.dragRight = dragRight
        self.holdScrollUp = holdScrollUp
        self.holdScrollDown = holdScrollDown
        self.doubleTapAction = doubleTapAction
    }

    /// 是否需要拦截这个键（有任何拖动/按住滚动的手势）
    var hasGesture: Bool {
        if [dragUp, dragDown, dragLeft, dragRight, holdScrollUp, holdScrollDown].contains(where: { $0 != .none }) { return true }
        if doubleTapAction != .none { return true }
        // 短按本身是需要我们代发的动作（如查词典）时也要拦截
        return !shortPressAction.isClick && shortPressAction != .none
    }

    enum CodingKeys: String, CodingKey {
        case buttonNumber, label, shortPressAction, dragUp, dragDown, dragLeft, dragRight, holdScrollUp, holdScrollDown
        case doubleTapAction
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        buttonNumber = try c.decode(Int.self, forKey: .buttonNumber)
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
        holdScrollUp = a(.holdScrollUp, .none)
        holdScrollDown = a(.holdScrollDown, .none)
        doubleTapAction = a(.doubleTapAction, .none)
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
    /// 双指旋转灵敏度（负数 = 反转旋转方向）
    var rotationSensitivity: Double
    /// 按住某个键向左滚球：左滚动作是“后退”时，从左滚被识别（越过 dragThresholdPx）起持续超过这个毫秒数再松手，
    /// 改为打开通知中心（而不是后退）。更早松手仍然是后退。
    var longLeftSwipeDurationMs: Double
    /// 按键 3 长按读秒进入拖动模式所需的时长（秒），范围 0.3...3.0，默认 0.8
    var threeFingerDragHoldSeconds: Double
    /// 界面语言（system = 跟随系统）
    var language: AppLanguage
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
            rotationSensitivity: 1.0,
            buttons: [])
        c.longLeftSwipeDurationMs = 270.0
        c.threeFingerDragHoldSeconds = 0.8
        c.language = .system
        c.buttons = PresetLibrary.buttons(for: .aFourFingerFull)
        return c
    }

    func mapping(forButton number: Int) -> ButtonMapping? {
        buttons.first { $0.buttonNumber == number }
    }

    enum CodingKeys: String, CodingKey {
        case activePreset, gestureEngine, dragThresholdPx, swipeSensitivity, zoomSensitivity
        case lockCursorDuringGesture, naturalSwipeDirection, fullSwipeDistancePx, scrollTriggerTicks, buttons
        case doubleTapIntervalMs, rotationSensitivity
        case longLeftSwipeDurationMs
        case threeFingerDragHoldSeconds
        case language
    }

    init(activePreset: PresetID, gestureEngine: GestureEngineMode, dragThresholdPx: Double, swipeSensitivity: Double,
         zoomSensitivity: Double, lockCursorDuringGesture: Bool, naturalSwipeDirection: Bool, fullSwipeDistancePx: Double,
         scrollTriggerTicks: Double, doubleTapIntervalMs: Double, rotationSensitivity: Double,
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
        self.rotationSensitivity = rotationSensitivity
        self.longLeftSwipeDurationMs = 270.0
        self.threeFingerDragHoldSeconds = 0.8
        self.language = .system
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
        rotationSensitivity = (try? c.decodeIfPresent(Double.self, forKey: .rotationSensitivity)) ?? d.rotationSensitivity
        longLeftSwipeDurationMs = (try? c.decodeIfPresent(Double.self, forKey: .longLeftSwipeDurationMs)) ?? 270.0
        threeFingerDragHoldSeconds = (try? c.decodeIfPresent(Double.self, forKey: .threeFingerDragHoldSeconds)) ?? 0.8
        language = (try? c.decodeIfPresent(AppLanguage.self, forKey: .language)) ?? .system
        buttons = (try? c.decodeIfPresent([ButtonMapping].self, forKey: .buttons)) ?? PresetLibrary.buttons(for: activePreset)
        if buttons.isEmpty { buttons = PresetLibrary.buttons(for: .aFourFingerFull) }
    }
}
