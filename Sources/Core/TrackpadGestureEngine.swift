import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// 手势种类
enum DockMotion: Int {
    case horizontal = 1   // 左右切桌面
    case vertical = 2     // 上：调度中心 / 下：应用窗口
    case pinch = 3        // 显示桌面 / 启动台
}

enum HIDPhase {
    static let began: Int64 = 1
    static let changed: Int64 = 2
    static let ended: Int64 = 4
    static let cancelled: Int64 = 8
}

/// 把轨迹球的动作转换成妙控板手势。
/// 两种模式：
/// - native_smooth：注入 macOS 原生手势事件（DockSwipe / Magnify / 导航轻扫），画面跟手
/// - shortcut_trigger：发送系统快捷键（Control+方向键等），稳定但没有跟手动画
final class TrackpadGestureEngine {
    static let shared = TrackpadGestureEngine()

    /// 我们自己发出的事件都打上这个标记，事件拦截器据此放行，避免重复拦截
    static let syntheticTag: Int64 = 0x5450_4144  // "TPAD"

    private var config: AppConfig { ConfigManager.shared.config }

    // MARK: DockSwipe 状态

    private(set) var dockActive = false
    private var dockMotion: DockMotion = .horizontal
    private var dockProgress: Double = 0
    private var dockLastDelta: Double = 0

    // MARK: Magnify 状态

    private(set) var magnifyActive = false

    // MARK: Rotate 状态

    private(set) var rotateActive = false

    private init() {}

    var nativeAvailable: Bool {
        if PrivateHIDBridge.shared.isMacOS27OrLater { return PrivateHIDBridge.shared.isAvailable }
        return true
    }

    private var useNative: Bool {
        config.gestureEngine == .nativeSmooth && nativeAvailable
    }

    // MARK: - 连续 DockSwipe（跟手）

    /// 进度单位：Dock 的 progress 约为“屏幕宽度”的比例，1.0 左右完成一次切换。
    private func progressPerPixel() -> Double {
        let dist = max(60.0, config.fullSwipeDistancePx)
        return config.swipeSensitivity / dist
    }

    /// 开始一次跟手 DockSwipe。若当前模式不支持跟手，返回 false，由调用方在松手时走离散触发。
    @discardableResult
    func beginDock(_ motion: DockMotion, initialDeltaPx: Double) -> Bool {
        guard useNative else { return false }
        if dockActive { endDock(cancelled: true) }
        dockMotion = motion
        dockProgress = initialDeltaPx * progressPerPixel()
        dockLastDelta = dockProgress
        dockActive = true
        postDock(phase: HIDPhase.began)
        return true
    }

    func changeDock(deltaPx: Double) {
        guard dockActive else { return }
        let d = deltaPx * progressPerPixel()
        if d == 0 { return }
        dockProgress += d
        dockLastDelta = d
        postDock(phase: HIDPhase.changed)
    }

    func endDock(cancelled: Bool = false) {
        guard dockActive else { return }
        dockActive = false
        // 若最后一次移动方向与累计方向相反，视为取消（回到原位）
        var phase = HIDPhase.ended
        if cancelled || (dockLastDelta != 0 && dockProgress != 0 && (dockLastDelta < 0) != (dockProgress < 0)) {
            phase = HIDPhase.cancelled
        }
        postDock(phase: phase)
        // macOS 27 上偶发“卡住”的过渡，补发结束事件以稳定收尾
        let motion = dockMotion
        let last = dockLastDelta
        let progress = dockProgress
        for delay in [0.2, 0.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, !self.dockActive else { return }
                self.postDockRaw(motion: motion, phase: phase, progress: progress, exitSpeed: last * 100)
            }
        }
    }

    private func postDock(phase: Int64) {
        let isEnd = phase == HIDPhase.ended || phase == HIDPhase.cancelled
        postDockRaw(motion: dockMotion, phase: phase, progress: dockProgress, exitSpeed: isEnd ? dockLastDelta * 100 : nil)
    }

    private func postDockRaw(motion: DockMotion, phase: Int64, progress: Double, exitSpeed: Double?) {
        if PrivateHIDBridge.shared.isMacOS27OrLater {
            guard let e = PrivateHIDBridge.shared.makeDockSwipeEvent(motion: motion.rawValue, phase: phase,
                                                                      progress: progress, velocity: exitSpeed) else { return }
            tag(e)
            e.post(tap: .cgSessionEventTap)
            return
        }

        // macOS 26 及以前：CGEvent 私有字段方式
        guard let e29 = CGEvent(source: nil), let e30 = CGEvent(source: nil) else { return }
        func f(_ n: UInt32) -> CGEventField { CGEventField(rawValue: n)! }
        e29.setDoubleValueField(f(55), value: 29)
        e29.setDoubleValueField(f(41), value: 33231)

        e30.setDoubleValueField(f(55), value: 30)
        e30.setDoubleValueField(f(110), value: 23)
        e30.setDoubleValueField(f(132), value: Double(phase))
        e30.setDoubleValueField(f(134), value: Double(phase))
        e30.setDoubleValueField(f(124), value: progress)
        let fl = Float32(progress)
        e30.setIntegerValueField(f(135), value: Int64(fl.bitPattern))
        e30.setDoubleValueField(f(41), value: 33231)
        let weird = Double(Float32(bitPattern: UInt32(motion.rawValue)))
        e30.setDoubleValueField(f(119), value: weird)
        e30.setDoubleValueField(f(139), value: weird)
        e30.setDoubleValueField(f(123), value: Double(motion.rawValue))
        e30.setDoubleValueField(f(165), value: Double(motion.rawValue))
        e30.setIntegerValueField(f(136), value: 0)
        if let s = exitSpeed {
            e30.setDoubleValueField(f(129), value: s)
            e30.setDoubleValueField(f(130), value: s)
        }
        tag(e30); tag(e29)
        e30.post(tap: .cgSessionEventTap)
        e29.post(tap: .cgSessionEventTap)
    }

    // MARK: - 捏合缩放（Magnify）

    func beginMagnify() {
        guard useNative else { return }
        if magnifyActive { endMagnify() }
        magnifyActive = true
        postMagnify(0, phase: HIDPhase.began)
    }

    /// amount：本次缩放增量（正 = 放大）
    func changeMagnify(_ amount: Double) {
        guard magnifyActive, amount != 0 else { return }
        postMagnify(amount * config.zoomSensitivity, phase: HIDPhase.changed)
    }

    func endMagnify() {
        guard magnifyActive else { return }
        magnifyActive = false
        postMagnify(0, phase: HIDPhase.ended)
    }

    private func postMagnify(_ amount: Double, phase: Int64) {
        guard let e = CGEvent(source: nil) else { return }
        e.type = CGEventType(rawValue: 29)!
        e.setIntegerValueField(CGEventField(rawValue: 110)!, value: 8)   // kIOHIDEventTypeZoom
        e.setIntegerValueField(CGEventField(rawValue: 132)!, value: phase)
        e.setDoubleValueField(CGEventField(rawValue: 113)!, value: amount)
        tag(e)
        e.post(tap: .cghidEventTap)
    }

    // MARK: - 双指旋转（Rotation）

    func beginRotate() {
        guard useNative else { return }
        if rotateActive { endRotate() }
        rotateActive = true
        postRotate(0, phase: HIDPhase.began)
    }

    /// degrees：本次旋转增量（度）。AppKit 约定正值 = 逆时针；rotationSensitivity 为负时反转方向。
    func changeRotate(_ degrees: Double) {
        guard rotateActive, degrees != 0 else { return }
        postRotate(degrees * config.rotationSensitivity, phase: HIDPhase.changed)
    }

    func endRotate() {
        guard rotateActive else { return }
        rotateActive = false
        postRotate(0, phase: HIDPhase.ended)
    }

    private func postRotate(_ degrees: Double, phase: Int64) {
        guard let e = CGEvent(source: nil) else { return }
        e.type = CGEventType(rawValue: 29)!                                  // NSEventTypeGesture
        e.setIntegerValueField(CGEventField(rawValue: 110)!, value: 5)      // kIOHIDEventTypeRotation
        e.setIntegerValueField(CGEventField(rawValue: 132)!, value: phase)
        // 旋转角度在字段 114（Mac Mouse Fix TouchSimulator 的做法）；113 是缩放量，旋转事件里保持 0
        e.setDoubleValueField(CGEventField(rawValue: 114)!, value: degrees)
        tag(e)
        e.post(tap: .cghidEventTap)
    }

    // MARK: - 双指前进 / 后退（导航轻扫）

    private func postNavigationSwipe(left: Bool) {
        guard let e = CGEvent(source: nil) else { return }
        e.setIntegerValueField(CGEventField(rawValue: 55)!, value: 29)
        e.setIntegerValueField(CGEventField(rawValue: 110)!, value: 16)  // kIOHIDEventTypeNavigationSwipe
        e.setIntegerValueField(CGEventField(rawValue: 132)!, value: HIDPhase.began)
        e.setIntegerValueField(CGEventField(rawValue: 115)!, value: left ? 4 : 8)  // kIOHIDSwipeLeft / Right
        tag(e)
        e.post(tap: .cghidEventTap)
        e.setIntegerValueField(CGEventField(rawValue: 115)!, value: 0)
        e.setIntegerValueField(CGEventField(rawValue: 132)!, value: HIDPhase.ended)
        e.post(tap: .cghidEventTap)
    }

    private func postSmartZoom() {
        guard let e = CGEvent(source: nil) else { return }
        e.type = CGEventType(rawValue: 29)!                              // NSEventTypeGesture
        e.setIntegerValueField(CGEventField(rawValue: 110)!, value: 22)  // kIOHIDEventTypeZoomToggle
        tag(e)
        e.post(tap: .cghidEventTap)
    }

    // MARK: - 离散动作（松手时触发，或快捷键模式）

    func perform(_ action: GestureAction, customShortcut: KeyboardShortcutAction? = nil) {
        switch action {
        case .none, .passthrough, .leftClick, .rightClick, .middleClick:
            return
        case .spacesLeft, .spacesRight, .missionControl, .appExpose, .showDesktop, .launchpad:
            if useNative, playNativeSwipe(action) { return }
            postShortcut(for: action)
        case .notificationCenter:
            openNotificationCenter()
        case .back:
            if useNative { postNavigationSwipe(left: true) } else { postKey(kVK_ANSI_LeftBracket, flags: .maskCommand) }
        case .forward:
            if useNative { postNavigationSwipe(left: false) } else { postKey(kVK_ANSI_RightBracket, flags: .maskCommand) }
        case .zoomIn:
            postKey(kVK_ANSI_Equal, flags: .maskCommand)
        case .zoomOut:
            postKey(kVK_ANSI_Minus, flags: .maskCommand)
        case .smartZoom:
            if useNative { postSmartZoom() } else { postKey(kVK_ANSI_Equal, flags: .maskCommand) }
        case .rotate:
            return   // 连续手势，由 beginRotate / changeRotate / endRotate 驱动
        case .lookUp:
            // 三指轻点：查词典 / 预览链接（与系统快捷键 Control+Command+D 相同）
            postKey(kVK_ANSI_D, flags: [.maskControl, .maskCommand])
        case .customShortcut:
            guard let s = customShortcut else { return }
            postKey(s.keyCode, flags: s.cgFlags)
        }
    }

    /// 播放一段完整的原生滑动动画（began → changed… → ended）
    private func playNativeSwipe(_ action: GestureAction) -> Bool {
        let motion: DockMotion
        var sign: Double
        switch action {
        case .spacesLeft: motion = .horizontal; sign = 1
        case .spacesRight: motion = .horizontal; sign = -1
        case .missionControl: motion = .vertical; sign = 1
        case .appExpose: motion = .vertical; sign = -1
        case .showDesktop: motion = .pinch; sign = 1
        case .launchpad: motion = .pinch; sign = -1
        default: return false
        }
        if !config.naturalSwipeDirection { sign = -sign }
        if dockActive { endDock(cancelled: true) }

        let total = sign * 2.0
        let steps = 18
        let step = total / Double(steps)
        dockMotion = motion
        dockActive = true
        dockProgress = step
        dockLastDelta = step
        postDock(phase: HIDPhase.began)
        for i in 1..<steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.008 * Double(i)) { [weak self] in
                guard let self, self.dockActive else { return }
                self.dockProgress += step
                self.postDock(phase: HIDPhase.changed)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.008 * Double(steps)) { [weak self] in
            guard let self, self.dockActive else { return }
            self.dockActive = false
            self.dockLastDelta = step
            self.postDock(phase: HIDPhase.ended)
        }
        return true
    }

    // MARK: - 快捷键

    private func postShortcut(for action: GestureAction) {
        switch action {
        case .missionControl: postKey(kVK_UpArrow, flags: .maskControl)
        case .appExpose: postKey(kVK_DownArrow, flags: .maskControl)
        case .spacesLeft: postKey(kVK_LeftArrow, flags: .maskControl)
        case .spacesRight: postKey(kVK_RightArrow, flags: .maskControl)
        case .showDesktop: postKey(kVK_F11, flags: [])           // 默认“显示桌面”快捷键
        case .launchpad: postLaunchpad()
        default: break
        }
    }

    private func postLaunchpad() {
        let candidates = [
            "/System/Applications/Apps.app",
            "/System/Applications/Launchpad.app",
            "/Applications/Launchpad.app",
        ]
        for p in candidates where FileManager.default.fileExists(atPath: p) {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: p), configuration: NSWorkspace.OpenConfiguration())
            return
        }
        postKey(kVK_F4, flags: [])
    }

    private func openNotificationCenter() {
        // 模拟点击菜单栏右上角的日期时间（通知中心入口）
        guard let screen = NSScreen.screens.first else { return }
        let point = CGPoint(x: screen.frame.maxX - 60, y: 12)
        guard let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left),
              let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left) else { return }
        let saved = CGEvent(source: nil)?.location
        tag(down); tag(up)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        if let s = saved {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { CGWarpMouseCursorPosition(s) }
        }
    }

    func postKey(_ keyCode: Int, flags: CGEventFlags) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: false) else { return }
        down.flags = flags
        up.flags = flags
        tag(down); tag(up)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    /// 补发一次原始点击
    func replayClick(buttonNumber: Int, at location: CGPoint, clickCount: Int64, flags: CGEventFlags) {
        let downType: CGEventType
        let upType: CGEventType
        let btn: CGMouseButton
        switch buttonNumber {
        case 1: (downType, upType, btn) = (.leftMouseDown, .leftMouseUp, .left)
        case 2: (downType, upType, btn) = (.rightMouseDown, .rightMouseUp, .right)
        default:
            downType = .otherMouseDown
            upType = .otherMouseUp
            btn = CGMouseButton(rawValue: UInt32(buttonNumber - 1)) ?? .center
        }
        guard let down = CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: location, mouseButton: btn),
              let up = CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: location, mouseButton: btn) else { return }
        for e in [down, up] {
            e.setIntegerValueField(.mouseEventButtonNumber, value: Int64(buttonNumber - 1))
            e.setIntegerValueField(.mouseEventClickState, value: max(1, clickCount))
            e.flags = flags
            tag(e)
        }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func tag(_ e: CGEvent) {
        e.setIntegerValueField(.eventSourceUserData, value: TrackpadGestureEngine.syntheticTag)
    }
}
