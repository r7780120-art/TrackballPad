import AppKit
import CoreGraphics
import Foundation

/// 侦测窗口用的事件记录
struct InspectorEvent {
    let time: Date
    let kind: String
    let detail: String
}

/// 用 CGEventTap 拦截轨迹球的按键、移动和滚轮，实现：
/// idle → pressed → draggingGesture 状态机
final class EventInterceptor {
    static let shared = EventInterceptor()

    enum State { case idle, pressed, draggingGesture, dragModeCountdown, dragMode }

    enum DragAxis { case undetermined, horizontal, vertical, upLeft, upRight, downLeft, downRight }

    private(set) var state: State = .idle
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var enabled = true
    /// 通过快捷键切换启用 / 暂停后回调（参数为新的启用状态），用于同步菜单栏
    var onToggleEnabled: ((Bool) -> Void)?
    /// 前台应用切换或排除状态变化时回调，用于同步菜单栏图标与提示
    var onFrontmostAppChanged: (() -> Void)?

    private(set) var frontmostBundleId: String?
    private(set) var frontmostAppName: String?
    private(set) var isCurrentAppExcluded: Bool = false
    private var workspaceObserver: NSObjectProtocol?

    /// 切换手势启用状态；暂停时会干净地结束正在进行的手势
    func toggleEnabled() {
        enabled.toggle()
        if !enabled { cancelInFlightGesture() }
        onToggleEnabled?(enabled)
    }

    /// 配置或前台应用变化后重新计算当前应用是否被排除
    func refreshExclusionState() {
        if frontmostBundleId == nil {
            let app = NSWorkspace.shared.frontmostApplication
            frontmostBundleId = app?.bundleIdentifier
            frontmostAppName = app?.localizedName
        }
        let excluded = config.isAppExcluded(frontmostBundleId)
        let becameExcluded = excluded && !isCurrentAppExcluded
        isCurrentAppExcluded = excluded
        if becameExcluded { cancelInFlightGesture() }
    }

    private func updateFrontmostApp(_ app: NSRunningApplication?) {
        frontmostBundleId = app?.bundleIdentifier
        frontmostAppName = app?.localizedName
        let excluded = config.isAppExcluded(frontmostBundleId)
        let becameExcluded = excluded && !isCurrentAppExcluded
        isCurrentAppExcluded = excluded
        if becameExcluded { cancelInFlightGesture() }
        onFrontmostAppChanged?()
    }

    private func cancelInFlightGesture() {
        cancelPendingTap()
        cancelDragModeCountdown()
        swallowDragExitUp = false
        if dragModeButtonDown { postLeftButton(.leftMouseUp, at: currentPointerLocation()) }
        if engine.magnifyActive { engine.endMagnify() }
        if engine.rotateActive { engine.endRotate() }
        if engine.dockActive { engine.endDock(cancelled: true) }
        resetToIdle()
        usedScroll = false
    }

    /// ⌃⌘= ：全局切换暂停 / 启用手势
    private func isToggleShortcut(_ event: CGEvent) -> Bool {
        guard event.getIntegerValueField(.keyboardEventKeycode) == 24 else { return false }   // kVK_ANSI_Equal
        let mods = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        return mods == [.maskCommand, .maskControl]
    }

    /// ⌃⌘⌫ ：全局切换排除 / 取消排除当前前台应用
    private func isExcludeShortcut(_ event: CGEvent) -> Bool {
        guard event.getIntegerValueField(.keyboardEventKeycode) == 51 else { return false }   // kVK_Delete (Backspace)
        let mods = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        return mods == [.maskCommand, .maskControl]
    }

    /// 切换当前前台应用的排除状态
    func toggleExcludeFrontmostApp() {
        let app = NSWorkspace.shared.frontmostApplication
        guard let bundleId = app?.bundleIdentifier, !bundleId.isEmpty, bundleId != Bundle.main.bundleIdentifier else { return }
        ConfigManager.shared.toggleExcluded(bundleId)
        onFrontmostAppChanged?()
    }

    // pressed 状态
    private var activeButton = 0            // 1 起算（单键或组合键首键）
    private var activeButtons: Set<Int> = []
    private var activeMapping: ButtonMapping?
    /// 实时记录当前按住的实体按键编号及其按下时间（用于严格“同时按下”的组合键判定）
    private var heldButtons: Set<Int> = []
    private var heldButtonTimes: [Int: TimeInterval] = [:]
    /// 组合键各键之间允许的最大按下时间差（秒），从配置读取
    private var chordSimultaneousWindow: TimeInterval {
        max(0.0, config.chordSimultaneousWindowMs / 1000.0)
    }
    /// 仅记录“Down 事件确实被我们吞掉了”的按键；
    /// 只有这里的按键在松开时才会被吞掉 Up，保证 macOS 永远不会因为 Down/Up 不配对而卡键。
    private var swallowedDownButtons: Set<Int> = []
    private var anchor = CGPoint.zero
    private var pressLocation = CGPoint.zero
    private var accumX: Double = 0          // 从按下开始累计的位移（右为正）
    private var accumY: Double = 0          // 从按下开始累计的位移（下为正）
    private var pressClickCount: Int64 = 1
    private var pressFlags: CGEventFlags = []
    private var scrollAccum: Double = 0
    private var usedScroll = false
    /// 当前这段“向左滚”的开始时间（秒，systemUptime）：左滚被识别时开始计时；向左的净位移回到 0 或变成向右时清零，再次向左时重新计时
    private var leftSwipeStartedAt: TimeInterval?

    // draggingGesture 状态
    private var axis: DragAxis = .undetermined
    private var chosenAction: GestureAction = .none
    private var liveDock = false            // 是否正在跟手驱动 DockSwipe
    private var liveSign: Double = 1
    /// 本次拖动是否在跟手驱动双指捏合缩放（按住 + 上下滚球 = 缩放）
    private var liveDragZoom = false
    /// 拖动缩放的方向：dragUp 配成 zoom_out 时反转
    private var dragZoomSign: Double = 1
    /// 拖动缩放的投影单位向量（竖直默认 (0, -1)，斜向为对应 45° 对角线单位向量）
    private var dragZoomUnitX: Double = 0
    private var dragZoomUnitY: Double = -1

    // 短按两下（双击）判定：只有配置了 doubleTapAction 的按键才会延迟单次短按
    private struct PendingTap {
        let button: Int
        let buttons: Set<Int>
        let single: GestureAction
        let double: GestureAction
        let singleShortcut: KeyboardShortcutAction?
        let doubleShortcut: KeyboardShortcutAction?
        let location: CGPoint
        let clickCount: Int64
        let flags: CGEventFlags
    }
    private var pendingTap: PendingTap?
    private var pendingTapTimer: DispatchWorkItem?
    /// 第二次按下发生在等待双击期间（要等它松手才知道是双击还是拖动）
    private var secondTapCandidate = false

    // MARK: 按键 3 长按读秒 → 拖动模式（近似三指拖移）
    /// 读秒的按键编号
    private static let dragModeButton = 3
    private var dragCountdownTimer: DispatchSourceTimer?
    private var dragCountdownStart: TimeInterval = 0
    private var dragCountdownDuration: TimeInterval = 1.0
    /// 读秒至少持续这么久才显示进度圈，避免普通短按（查词典）时闪一下
    private static let dragRingAppearDelay: TimeInterval = 0.15
    /// 拖动模式中是否已经发出左键按下（尚未松开）
    private var dragModeButtonDown = false
    /// 拖动模式中再次按下按键 3（放下并退出）之后，要吞掉的那次按键 3 松开
    private var swallowDragExitUp = false
    /// 进入拖动模式后，按键 3 是否还没松开（进入时按键 3 仍按着；这次松开不放下）
    private var dragModeAwaitingInitialRelease = false
    private var dragLastLocation = CGPoint.zero

    private var config: AppConfig { ConfigManager.shared.config }
    private let engine = TrackpadGestureEngine.shared

    /// 侦测窗口的回调
    var inspectorHandler: ((InspectorEvent) -> Void)?
    var inspectorActive = false

    // MARK: 按键录制（绑定页用）
    /// 快捷键录制中：为 true 时暂停拦截全局 ⌃⌘= / ⌃⌘⌫ 快捷键，避免录制冲突
    var isCapturingShortcut = false
    /// 录制中：支持单键或同时按住的组合键，所有按下的键全部松开后回调 [Int]
    private(set) var isCapturingButton = false
    private var captureCompletion: (([Int]) -> Void)?
    private var captureProgressHandler: (([Int]) -> Void)?
    private var captureCancelHandler: (() -> Void)?
    /// 判断左键按下的位置是否在本程序自己的窗口上（例如「取消」按钮），由界面提供
    var captureShouldPassLeftClick: ((CGPoint) -> Bool)?
    /// 本次录制收集到的全部键号
    private var capturedButtons: Set<Int> = []
    /// 本次录制期间当前仍处于按下状态的键号
    private var captureHeldButtons: Set<Int> = []
    /// 已录制、等待吞掉对应“松开”事件的按键
    private var captureSwallowUpButtons: Set<Int> = []
    private var captureTimeout: DispatchWorkItem?

    private init() {
        let app = NSWorkspace.shared.frontmostApplication
        frontmostBundleId = app?.bundleIdentifier
        frontmostAppName = app?.localizedName
        isCurrentAppExcluded = config.isAppExcluded(frontmostBundleId)
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                ?? NSWorkspace.shared.frontmostApplication
            self?.updateFrontmostApp(app)
        }
    }

    // MARK: - 启动 / 停止

    var isRunning: Bool { tap != nil }

    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [
            .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged,
            .mouseMoved, .scrollWheel,
            .keyDown,
        ]
        var mask: CGEventMask = 0
        for t in types { mask |= CGEventMask(1) << CGEventMask(t.rawValue) }

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let me = Unmanaged<EventInterceptor>.fromOpaque(refcon).takeUnretainedValue()
            return me.handle(type: type, event: event)
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                        place: .headInsertEventTap,
                                        options: .defaultTap,
                                        eventsOfInterest: mask,
                                        callback: callback,
                                        userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            return false
        }
        tap = t
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    func stop() {
        cancelPendingTap()
        cancelDragModeCountdown()
        swallowDragExitUp = false
        if dragModeButtonDown { postLeftButton(.leftMouseUp, at: currentPointerLocation()) }
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false) }
        if let s = runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        tap = nil
        runLoopSource = nil
        resetToIdle()
    }

    // MARK: - 事件处理

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return pass
        }

        // 我们自己补发的事件直接放行
        if event.getIntegerValueField(.eventSourceUserData) == TrackpadGestureEngine.syntheticTag {
            return pass
        }

        // 全局快捷键 ⌃⌘=：在 enabled 判断之前处理，暂停后也能再次按下恢复
        if type == .keyDown, !isCapturingShortcut, isToggleShortcut(event) {
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                DispatchQueue.main.async { [weak self] in self?.toggleEnabled() }
            }
            return nil   // 吞掉，避免输入 “=” 或发出提示音
        }

        // 全局快捷键 ⌃⌘⌫：在 enabled / 排除判断之前处理，排除后也能再次按下恢复
        if type == .keyDown, !isCapturingShortcut, isExcludeShortcut(event) {
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                DispatchQueue.main.async { [weak self] in self?.toggleExcludeFrontmostApp() }
            }
            return nil   // 吞掉，避免删除文字或发出提示音
        }

        if inspectorActive { reportToInspector(type: type, event: event) }

        if isCapturingButton || !captureSwallowUpButtons.isEmpty {
            if let handled = handleCapture(type: type, event: event) {
                switch handled {
                case .swallow: return nil
                case .pass(let e): return e
                }
            }
        }

        guard enabled, !isCurrentAppExcluded else { return pass }

        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            return buttonDown(type: type, event: event)
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            return buttonUp(type: type, event: event)
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .mouseMoved:
            return moved(event: event)
        case .scrollWheel:
            return scrolled(event: event)
        default:
            return pass
        }
    }

    // MARK: - 按键录制（支持单键或同时按下的组合键）

    /// 开始录制：支持单键或同时按住的多键组合（如 1+2、1+2+4）。
    /// 从按下第一个键开始持续收集，直到所有已按下的键全部松开，按升序回调 [Int]。
    /// 左键如果点在本程序窗口内且尚未按下其他键，则照常交给界面（例如「取消」按钮）。
    /// 按 Esc、调用 cancelButtonCapture() 或超时（20 秒）都会取消录制。
    func beginButtonCapture(completion: @escaping ([Int]) -> Void,
                            onProgress: (([Int]) -> Void)? = nil,
                            onCancel: (() -> Void)? = nil) {
        if isCapturingButton { cancelButtonCapture() }
        captureCompletion = completion
        captureProgressHandler = onProgress
        captureCancelHandler = onCancel
        capturedButtons.removeAll()
        captureHeldButtons.removeAll()
        captureSwallowUpButtons.removeAll()
        isCapturingButton = true
        let work = DispatchWorkItem { [weak self] in self?.cancelButtonCapture() }
        captureTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    func cancelButtonCapture() {
        guard isCapturingButton else { return }
        isCapturingButton = false
        captureTimeout?.cancel()
        captureTimeout = nil
        captureCompletion = nil
        captureProgressHandler = nil
        capturedButtons.removeAll()
        captureHeldButtons.removeAll()
        let cancel = captureCancelHandler
        captureCancelHandler = nil
        cancel?()
    }

    /// 返回 nil 表示事件与录制无关，继续正常处理
    private enum CaptureResult { case swallow, pass(Unmanaged<CGEvent>) }

    private func handleCapture(type: CGEventType, event: CGEvent) -> CaptureResult? {
        let pass = Unmanaged.passUnretained(event)
        switch type {
        case .keyDown:
            guard isCapturingButton else { return nil }
            if event.getIntegerValueField(.keyboardEventKeycode) == 53 {   // Esc
                DispatchQueue.main.async { [weak self] in self?.cancelButtonCapture() }
                return .swallow
            }
            return nil
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            let n = buttonNumber(type: type, event: event)
            if isCapturingButton, captureHeldButtons.contains(n) {
                captureHeldButtons.remove(n)
                captureSwallowUpButtons.remove(n)
                if captureHeldButtons.isEmpty, !capturedButtons.isEmpty {
                    let result = capturedButtons.sorted()
                    isCapturingButton = false
                    captureTimeout?.cancel()
                    captureTimeout = nil
                    captureCancelHandler = nil
                    captureProgressHandler = nil
                    let done = captureCompletion
                    captureCompletion = nil
                    capturedButtons.removeAll()
                    if pendingTap != nil { firePendingSingleTap() }
                    if state != .idle { resetToIdle() }
                    DispatchQueue.main.async { done?(result) }
                }
                return .swallow
            }
            if captureSwallowUpButtons.remove(n) != nil {
                return .swallow
            }
            return nil
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            guard isCapturingButton else { return nil }
            let n = buttonNumber(type: type, event: event)
            if n == 1, captureHeldButtons.isEmpty, capturedButtons.isEmpty,
               captureShouldPassLeftClick?(event.location) == true {
                return .pass(pass)
            }
            if pendingTap != nil { firePendingSingleTap() }
            if state != .idle { resetToIdle() }
            capturedButtons.insert(n)
            captureHeldButtons.insert(n)
            captureSwallowUpButtons.insert(n)
            let snapshot = capturedButtons.sorted()
            if let progress = captureProgressHandler {
                DispatchQueue.main.async { progress(snapshot) }
            }
            return .swallow
        default:
            return nil
        }
    }

    private func buttonNumber(type: CGEventType, event: CGEvent) -> Int {
        switch type {
        case .leftMouseDown, .leftMouseUp: return 1
        case .rightMouseDown, .rightMouseUp: return 2
        default: return Int(event.getIntegerValueField(.mouseEventButtonNumber)) + 1
        }
    }

    private func buttonDown(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        let n = buttonNumber(type: type, event: event)
        let now = ProcessInfo.processInfo.systemUptime
        heldButtons.insert(n)
        heldButtonTimes[n] = now

        // 严格“同时按下”匹配：所有参与键的按下时间差必须 <= 60ms，且尚未开始拖动/滚动；
        // 先按一个键再按另一个键不会触发组合键。
        if heldButtons.count >= 2,
           state != .draggingGesture,
           !usedScroll,
           let chord = config.mapping(forButtons: heldButtons, in: frontmostBundleId),
           chord.hasGesture,
           let earliest = heldButtons.compactMap({ heldButtonTimes[$0] }).min(),
           (now - earliest) <= chordSimultaneousWindow {
            let chordSet = Set(chord.effectiveButtons)
            secondTapCandidate = false
            if let p = pendingTap {
                if p.buttons == chordSet {
                    // 同一组合键在双击间隔内再次同时按下：取消单次定时器，等松手判定双击
                    pendingTapTimer?.cancel()
                    pendingTapTimer = nil
                    secondTapCandidate = true
                } else {
                    firePendingSingleTap()
                }
            }
            if state != .idle {
                cancelDragModeCountdown()
                if engine.magnifyActive { engine.endMagnify() }
                if engine.rotateActive { engine.endRotate() }
                if engine.dockActive { engine.endDock(cancelled: true) }
                liveDock = false
                liveDragZoom = false
            }
            // 只把当前键（Down 即将被我们吞掉）加入 swallowedDownButtons；
            // 此前已经透传给系统的键（如早到几毫秒的左键 1）绝对不能吞掉它的 Up，防止卡键。
            swallowedDownButtons.insert(n)
            state = .pressed
            activeButton = chord.buttonNumber
            activeButtons = chordSet
            activeMapping = chord
            anchor = event.location
            pressLocation = event.location
            accumX = 0
            accumY = 0
            scrollAccum = 0
            usedScroll = false
            axis = .undetermined
            chosenAction = .none
            pressClickCount = event.getIntegerValueField(.mouseEventClickState)
            pressFlags = event.flags
            return nil
        }

        guard let m = config.mapping(forButton: n, in: frontmostBundleId), m.hasGesture else {
            // 没有手势的键：如果上一个手势键还按着，先结束
            // 等待双击判定的短按照常生效
            if pendingTap != nil && pendingTap?.buttons != [n] { firePendingSingleTap() }
            // 拖动模式中按下了没有手势的键（例如左键）：先放下，结束拖动模式，避免左键一直按着；再把这次按下交给系统
            if state == .dragMode { endDragMode(at: currentPointerLocation()) }
            if state == .dragModeCountdown { cancelDragModeCountdown(); resetToIdle() }
            return pass
        }
        // 拖动模式中再次按下按键 3：放下并退出拖动模式。这次按下和随后的松开都吞掉，
        // 不再触发查词典、新的读秒或滑动手势
        if state == .dragMode, n == Self.dragModeButton {
            endDragMode(at: currentPointerLocation())
            swallowDragExitUp = true
            return nil
        }
        // 拖动模式中按下了别的手势键：先放下并结束拖动模式（避免左键一直按着），再照常处理这个键
        if state == .dragMode { endDragMode(at: currentPointerLocation()) }
        if state == .dragModeCountdown { cancelDragModeCountdown(); resetToIdle() }

        // 若已有另一个手势键处于按下状态，先收尾
        if state != .idle { finishGestureOrClick(replayIfClick: false, location: event.location) }

        secondTapCandidate = false
        if pendingTap != nil {
            if pendingTap?.buttons == [n] {
                // 同一按键在双击间隔内再次按下：先停掉单次短按的定时器，等这次松手再判断
                pendingTapTimer?.cancel()
                pendingTapTimer = nil
                secondTapCandidate = true
            } else {
                // 按了别的键：之前那次短按立刻生效
                firePendingSingleTap()
            }
        }

        state = .pressed
        activeButton = n
        activeButtons = [n]
        activeMapping = m
        anchor = event.location
        pressLocation = event.location
        accumX = 0
        accumY = 0
        scrollAccum = 0
        usedScroll = false
        axis = .undetermined
        chosenAction = .none
        liveDock = false
        pressClickCount = event.getIntegerValueField(.mouseEventClickState)
        pressFlags = event.flags
        swallowedDownButtons.insert(n)
        if n == Self.dragModeButton {
            // 按键 3 按下且球不动：开始读秒，读满进入拖动模式
            startDragModeCountdown()
        }
        return nil   // 吞掉按下，松手时若没有拖动再补发点击
    }

    private func buttonUp(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        let n = buttonNumber(type: type, event: event)
        heldButtons.remove(n)
        heldButtonTimes.removeValue(forKey: n)
        let shouldSwallow = swallowedDownButtons.remove(n) != nil
        if swallowDragExitUp, n == Self.dragModeButton {
            // 放下并退出拖动模式的那次按键 3 松开：吞掉
            swallowDragExitUp = false
            return nil
        }
        if state == .dragMode {
            // 拖动模式中松开按键 3 不放下、不退出；进入拖动模式时仍按着的那次松开也一样
            if n == Self.dragModeButton {
                dragModeAwaitingInitialRelease = false
                return nil
            }
            return pass   // 别的键的松开照常放行
        }
        if state == .dragModeCountdown, n == activeButton {
            // 读秒未满就松开：仍是短按（查词典）
            cancelDragModeCountdown()
            state = .pressed
        }
        if state != .idle, activeButtons.contains(n) {
            finishGestureOrClick(replayIfClick: true, location: event.location)
            // 严格配对：只有 Down 被吞掉的键才吞掉 Up；透传过的键（如左键 1）必须放行 Up 避免系统卡死在按下态
            return shouldSwallow ? nil : pass
        }
        return shouldSwallow ? nil : pass
    }

    private func moved(event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        guard state != .idle else { return pass }

        if state == .dragMode {
            // 拖动模式：指针跟随滚球移动，并以“左键拖动”事件送出；不锁定指针
            dragLastLocation = event.location
            postLeftDragged(to: event.location,
                            dx: event.getIntegerValueField(.mouseEventDeltaX),
                            dy: event.getIntegerValueField(.mouseEventDeltaY))
            return nil
        }

        let dx = Double(event.getIntegerValueField(.mouseEventDeltaX))
        let dy = Double(event.getIntegerValueField(.mouseEventDeltaY))
        accumX += dx
        accumY += dy

        if state == .pressed || state == .dragModeCountdown {
            let dist = (accumX * accumX + accumY * accumY).squareRoot()
            if dist >= config.dragThresholdPx {
                // 读秒未满就滚过阈值：取消读秒，照原来的方向触发按键 3 的滑动手势
                if state == .dragModeCountdown { cancelDragModeCountdown() }
                state = .draggingGesture
                axis = resolveDragDirection(dx: accumX, dy: accumY, mapping: activeMapping)
                startDragGesture()
            }
        } else if state == .draggingGesture {
            continueDragGesture(dx: dx, dy: dy)
        }
        trackLeftSwipeDuration()

        if config.lockCursorDuringGesture {
            CGWarpMouseCursorPosition(anchor)
            return nil   // 吞掉移动，指针保持不动
        }
        return pass
    }

    private func scrolled(event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        guard state != .idle, let m = activeMapping else { return pass }
        if state == .dragMode { return pass }
        guard m.holdScrollUp != .none || m.holdScrollDown != .none else { return pass }
        // 扭球了就不算“短按两下”的第二下：之前那次短按照常生效
        if secondTapCandidate { secondTapCandidate = false; firePendingSingleTap() }

        var delta = Double(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))
        if delta == 0 { delta = Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis1)) }
        // 有些滚环 / 扭球只产生水平滚动：垂直方向没有变化时改用水平轴
        if delta == 0 { delta = Double(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)) }
        if delta == 0 { delta = Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis2)) }
        if delta == 0 { return nil }
        usedScroll = true

        let wantsRotate = (m.holdScrollUp == .rotate || m.holdScrollDown == .rotate)
        let wantsZoom = (m.holdScrollUp == .zoomIn || m.holdScrollUp == .zoomOut ||
                         m.holdScrollDown == .zoomIn || m.holdScrollDown == .zoomOut)
        if wantsRotate {
            // 按住 + 扭球 = 双指旋转（连续跟手）
            if config.gestureEngine == .nativeSmooth && engine.nativeAvailable {
                if !engine.rotateActive {
                    engine.beginRotate()
                }
                engine.changeRotate(delta)
            }
        } else if wantsZoom && config.gestureEngine == .nativeSmooth && engine.nativeAvailable {
            if !engine.magnifyActive {
                engine.beginMagnify()
            }
            // 扭球向上（delta > 0）= 放大
            let dir: Double = (m.holdScrollUp == .zoomOut) ? -1 : 1
            engine.changeMagnify(delta * 0.01 * dir)
        } else {
            scrollAccum += delta
            let threshold = max(1, config.scrollTriggerTicks)
            if scrollAccum >= threshold {
                scrollAccum = 0
                engine.perform(m.holdScrollUp, customShortcut: m.shortcut(for: "holdScrollUp"))
            } else if scrollAccum <= -threshold {
                scrollAccum = 0
                engine.perform(m.holdScrollDown, customShortcut: m.shortcut(for: "holdScrollDown"))
            }
        }
        return nil   // 吞掉滚动，避免页面跟着滚
    }

    // MARK: - 手势逻辑

    /// 当当前按键绑定了斜向动作（左上 / 右上 / 左下 / 右下）且位移落在对角线 ±22.5° 扇区时判定为斜向；
    /// 未绑定对应斜向动作时保持原来的四方向判定，不影响原有手感。
    private func resolveDragDirection(dx: Double, dy: Double, mapping: ButtonMapping?) -> DragAxis {
        let ax = abs(dx), ay = abs(dy)
        if let m = mapping, ax > 0 {
            let ratio = ay / ax
            // tan(22.5°) ≈ 0.4142, tan(67.5°) ≈ 2.4142
            if ratio >= 0.4142 && ratio <= 2.4142 {
                if dx < 0 && dy < 0 && m.dragUpLeft != .none { return .upLeft }
                if dx > 0 && dy < 0 && m.dragUpRight != .none { return .upRight }
                if dx < 0 && dy > 0 && m.dragDownLeft != .none { return .downLeft }
                if dx > 0 && dy > 0 && m.dragDownRight != .none { return .downRight }
            }
        }
        return ax >= ay ? .horizontal : .vertical
    }

    private func slotFor(axis: DragAxis, positive: Bool) -> String {
        switch axis {
        case .horizontal: return positive ? "dragRight" : "dragLeft"
        case .vertical: return positive ? "dragDown" : "dragUp"
        case .upLeft: return "dragUpLeft"
        case .upRight: return "dragUpRight"
        case .downLeft: return "dragDownLeft"
        case .downRight: return "dragDownRight"
        case .undetermined: return "shortPress"
        }
    }

    private func actionFor(axis: DragAxis, positive: Bool) -> GestureAction {
        guard let m = activeMapping else { return .none }
        switch axis {
        case .horizontal:
            // accumX > 0 表示向右滚
            return positive ? m.dragRight : m.dragLeft
        case .vertical:
            // accumY > 0 表示向下滚
            return positive ? m.dragDown : m.dragUp
        case .upLeft:
            return m.dragUpLeft
        case .upRight:
            return m.dragUpRight
        case .downLeft:
            return m.dragDownLeft
        case .downRight:
            return m.dragDownRight
        case .undetermined:
            return .none
        }
    }

    private func isDockAction(_ a: GestureAction) -> DockMotion? {
        switch a {
        case .spacesLeft, .spacesRight: return .horizontal
        case .missionControl, .appExpose: return .vertical
        case .showDesktop, .launchpad: return .pinch
        default: return nil
        }
    }

    /// 把“屏幕方向的位移”换成 Dock 进度方向。
    /// 默认（naturalSwipeDirection = true）：向左滚 = 手指左滑 = 去右边桌面；向上滚 = 调度中心。
    private func dockDelta(motion: DockMotion, dx: Double, dy: Double) -> Double {
        var d: Double
        switch motion {
        case .horizontal: d = -dx
        case .vertical: d = -dy
        case .pinch: d = -dy
        }
        if !config.naturalSwipeDirection { d = -d }
        return d
    }

    /// 拖动 1 像素对应的缩放量（与扭球缩放的 0.01 / 滚动单位量级一致）
    private static let dragZoomPerPixel = 0.01

    private static func isZoom(_ a: GestureAction) -> Bool { a == .zoomIn || a == .zoomOut }

    /// 返回斜向方向对应的单位向量（用于连续缩放的位移投影）
    private static func diagonalUnitVector(for axis: DragAxis) -> (Double, Double)? {
        let s = 1.0 / 2.0.squareRoot()
        switch axis {
        case .upRight: return (s, -s)
        case .downLeft: return (-s, s)
        case .upLeft: return (-s, -s)
        case .downRight: return (s, s)
        default: return nil
        }
    }

    private func startDragGesture() {
        let positive = axis == .horizontal ? accumX > 0 : accumY > 0
        chosenAction = actionFor(axis: axis, positive: positive)
        if let (ux, uy) = Self.diagonalUnitVector(for: axis) {
            // 如果斜向绑定的是放大/缩小，走连续跟手的双指捏合缩放，手感与上下滚球缩放一致
            if Self.isZoom(chosenAction) {
                dragZoomUnitX = ux
                dragZoomUnitY = uy
                dragZoomSign = (chosenAction == .zoomOut) ? -1 : 1
                if config.gestureEngine == .nativeSmooth && engine.nativeAvailable {
                    engine.beginMagnify()
                    liveDragZoom = true
                    let proj = accumX * dragZoomUnitX + accumY * dragZoomUnitY
                    engine.changeMagnify(proj * Self.dragZoomPerPixel * dragZoomSign)
                }
                return
            }
            // 其他斜向手势在松手时离散触发，避免与上下左右 Dock 跟手冲突
            liveDock = false
            return
        }
        if axis == .vertical, let m = activeMapping,
           Self.isZoom(m.dragUp) || Self.isZoom(m.dragDown) {
            // 按住 + 上下滚球 = 双指捏合缩放（连续跟手）
            dragZoomUnitX = 0
            dragZoomUnitY = -1
            dragZoomSign = (m.dragUp == .zoomOut || (m.dragUp == .none && m.dragDown == .zoomIn)) ? -1 : 1
            if config.gestureEngine == .nativeSmooth && engine.nativeAvailable {
                engine.beginMagnify()
                liveDragZoom = true
                engine.changeMagnify(-accumY * Self.dragZoomPerPixel * dragZoomSign)
            }
            return
        }
        guard let motion = isDockAction(chosenAction) else { return }
        // 同一轴的两个方向都必须是 Dock 类动作，才适合跟手（否则松手时离散触发）
        let other = actionFor(axis: axis, positive: !positive)
        guard other == .none || isDockAction(other) == motion else { return }
        let initial = axis == .horizontal ? dockDelta(motion: motion, dx: accumX, dy: 0)
                                          : dockDelta(motion: motion, dx: 0, dy: accumY)
        liveDock = engine.beginDock(motion, initialDeltaPx: initial)
        liveMotion = motion
    }

    private var liveMotion: DockMotion = .horizontal

    /// 记录向左滚球的持续时间：只在已经识别为手势、且当前净位移是向左（水平为主）时计时
    private func trackLeftSwipeDuration() {
        guard state == .draggingGesture else { return }
        let goingLeft = accumX < 0 && abs(accumX) >= abs(accumY)
        if goingLeft {
            if leftSwipeStartedAt == nil { leftSwipeStartedAt = ProcessInfo.processInfo.systemUptime }
        } else if accumX >= 0 {
            leftSwipeStartedAt = nil
        }
    }

    private func continueDragGesture(dx: Double, dy: Double) {
        if liveDragZoom {
            // 沿锁定方向（竖直或 45° 斜向对角线）投影位移，实现连续跟手捏合缩放
            let proj = dx * dragZoomUnitX + dy * dragZoomUnitY
            engine.changeMagnify(proj * Self.dragZoomPerPixel * dragZoomSign)
            return
        }
        guard liveDock else { return }
        let d = axis == .horizontal ? dockDelta(motion: liveMotion, dx: dx, dy: 0)
                                    : dockDelta(motion: liveMotion, dx: 0, dy: dy)
        engine.changeDock(deltaPx: d)
    }

    private func finishGestureOrClick(replayIfClick: Bool, location: CGPoint) {
        if state == .dragModeCountdown { cancelDragModeCountdown(); state = .pressed }
        if state == .dragMode { endDragMode(at: location); return }
        defer { resetToIdle() }
        guard let m = activeMapping else { return }

        if engine.magnifyActive { engine.endMagnify() }
        if engine.rotateActive { engine.endRotate() }
        let wasSecondTap = secondTapCandidate
        secondTapCandidate = false

        switch state {
        case .pressed:
            // 没有超过拖动阈值：视为短按
            if usedScroll {
                if wasSecondTap { firePendingSingleTap() }
                return
            }
            guard replayIfClick else {
                if wasSecondTap { firePendingSingleTap() }
                return
            }
            if wasSecondTap, let p = pendingTap, p.buttons == activeButtons {
                // 短按两下：取消等待中的单次短按，触发双击动作
                cancelPendingTap()
                performShortPress(p.double, customShortcut: p.doubleShortcut, button: p.button, location: p.location, clickCount: 2, flags: p.flags)
                return
            }
            if wasSecondTap { firePendingSingleTap() }

            if m.doubleTapAction != .none {
                // 只有配置了双击动作的按键才等待一小段时间，判断是否还有第二下
                schedulePendingTap(PendingTap(button: activeButton, buttons: activeButtons, single: m.shortPressAction, double: m.doubleTapAction,
                                              singleShortcut: m.shortcut(for: "shortPress"), doubleShortcut: m.shortcut(for: "doubleTap"),
                                              location: pressLocation, clickCount: pressClickCount, flags: pressFlags))
                return
            }
            performShortPress(m.shortPressAction, customShortcut: m.shortcut(for: "shortPress"), button: activeButton, location: pressLocation,
                              clickCount: pressClickCount, flags: pressFlags)
        case .draggingGesture:
            if wasSecondTap { firePendingSingleTap() }
            if liveDragZoom || (axis == .vertical && Self.isZoom(chosenAction)) {
                // 拖动缩放：使用开始时锁定的轴，松手时不再重新判定方向
                if !liveDragZoom, config.gestureEngine != .nativeSmooth || !engine.nativeAvailable {
                    // 快捷键模式：松手时按整体方向触发一次放大 / 缩小
                    engine.perform(accumY < 0 ? (dragZoomSign > 0 ? .zoomIn : .zoomOut) : (dragZoomSign > 0 ? .zoomOut : .zoomIn))
                }
                return
            }
            // 根据最终位移重新判定方向，避免中途改变方向后误触
            var finalAxis: DragAxis = resolveDragDirection(dx: accumX, dy: accumY, mapping: m)
            if axis != .undetermined, Self.isZoom(m.dragUp) || Self.isZoom(m.dragDown) {
                // 这个键的上下滚球是缩放：沿用开始时锁定的轴，左右滑不会因为后段偏移被误判成缩放
                finalAxis = axis
            }
            let positive = finalAxis == .horizontal ? accumX > 0 : accumY > 0
            var action = actionFor(axis: finalAxis, positive: positive)
            let slot = slotFor(axis: finalAxis, positive: positive)
            // 向左滚球分两档：左滚动作是“后退”时，从左滚被识别到松手持续达到 longLeftSwipeDurationMs → 通知中心（不再后退）。
            // 中途反向、松手时已不再是向左滚的，不会打开通知中心。
            if finalAxis == .horizontal, !positive,
               action == .back, let started = leftSwipeStartedAt,
               (ProcessInfo.processInfo.systemUptime - started) * 1000.0 >= max(0, config.longLeftSwipeDurationMs) {
                action = .notificationCenter
            }
            if liveDock {
                engine.endDock()
                return
            }
            engine.perform(action, customShortcut: m.shortcut(for: slot))
        case .idle, .dragModeCountdown, .dragMode:
            break
        }
    }

    // MARK: - 短按 / 双击

    /// 执行一次短按动作
    private func performShortPress(_ action: GestureAction, customShortcut: KeyboardShortcutAction? = nil, button: Int, location: CGPoint, clickCount: Int64, flags: CGEventFlags) {
        switch action {
        case .passthrough:
            engine.replayClick(buttonNumber: button, at: location, clickCount: clickCount, flags: flags)
        case .leftClick:
            engine.replayClick(buttonNumber: 1, at: location, clickCount: clickCount, flags: flags)
        case .rightClick:
            engine.replayClick(buttonNumber: 2, at: location, clickCount: clickCount, flags: flags)
        case .middleClick:
            engine.replayClick(buttonNumber: 3, at: location, clickCount: clickCount, flags: flags)
        case .none:
            break
        case .lookUp:
            engine.perform(.lookUp)
        case .customShortcut:
            engine.perform(.customShortcut, customShortcut: customShortcut)
        default:
            engine.perform(action)
        }
    }

    private func schedulePendingTap(_ tap: PendingTap) {
        cancelPendingTap()
        pendingTap = tap
        let interval = max(0.05, config.doubleTapIntervalMs / 1000.0)
        let work = DispatchWorkItem { [weak self] in
            self?.pendingTapTimer = nil
            self?.firePendingSingleTap()
        }
        pendingTapTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + interval, execute: work)
    }

    /// 等待期内没有第二下：执行单次短按
    private func firePendingSingleTap() {
        guard let p = pendingTap else { return }
        cancelPendingTap()
        performShortPress(p.single, customShortcut: p.singleShortcut, button: p.button, location: p.location, clickCount: p.clickCount, flags: p.flags)
    }

    private func cancelPendingTap() {
        pendingTapTimer?.cancel()
        pendingTapTimer = nil
        pendingTap = nil
        secondTapCandidate = false
    }

    private func resetToIdle() {
        if dragCountdownTimer != nil || state == .dragModeCountdown { cancelDragModeCountdown() }
        state = .idle
        liveDragZoom = false
        dragZoomUnitX = 0
        dragZoomUnitY = -1
        activeButton = 0
        activeButtons.removeAll()
        activeMapping = nil
        liveDock = false
        leftSwipeStartedAt = nil
        axis = .undetermined
        chosenAction = .none
    }

    // MARK: - 按键 3 长按读秒 → 拖动模式

    private func startDragModeCountdown() {
        cancelDragModeCountdown()
        let d = config.threeFingerDragHoldSeconds
        dragCountdownDuration = d.isFinite ? min(3.0, max(0.3, d)) : 0.8
        dragCountdownStart = ProcessInfo.processInfo.systemUptime
        state = .dragModeCountdown
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + 1.0 / 60.0, repeating: 1.0 / 60.0)
        t.setEventHandler { [weak self] in self?.dragCountdownTick() }
        dragCountdownTimer = t
        t.resume()
    }

    private func dragCountdownTick() {
        guard state == .dragModeCountdown, dragCountdownTimer != nil else { return }
        let elapsed = ProcessInfo.processInfo.systemUptime - dragCountdownStart
        if elapsed >= dragCountdownDuration {
            enterDragMode()
        } else if elapsed >= Self.dragRingAppearDelay {
            DragCountdownRing.shared.show(progress: elapsed / dragCountdownDuration)
        }
    }

    private func cancelDragModeCountdown() {
        dragCountdownTimer?.cancel()
        dragCountdownTimer = nil
        DragCountdownRing.shared.hide()
    }

    /// 读秒已满：进入拖动模式，按下左键并保持
    private func enterDragMode() {
        cancelDragModeCountdown()
        guard state == .dragModeCountdown else { return }
        state = .dragMode
        dragModeAwaitingInitialRelease = true
        let loc = currentPointerLocation()
        dragLastLocation = loc
        postLeftButton(.leftMouseDown, at: loc)
        dragModeButtonDown = true
    }

    /// 结束拖动模式：松开左键（放下）
    private func endDragMode(at location: CGPoint) {
        if dragModeButtonDown { postLeftButton(.leftMouseUp, at: location) }
        dragModeButtonDown = false
        resetToIdle()
    }

    /// 当前指针位置（CG 坐标）
    private func currentPointerLocation() -> CGPoint {
        CGEvent(source: nil)?.location ?? dragLastLocation
    }

    private func postLeftButton(_ type: CGEventType, at location: CGPoint) {
        guard let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .left) else { return }
        e.setIntegerValueField(.mouseEventButtonNumber, value: 0)
        e.setIntegerValueField(.mouseEventClickState, value: 1)
        e.setIntegerValueField(.eventSourceUserData, value: TrackpadGestureEngine.syntheticTag)
        e.post(tap: .cghidEventTap)
        if type == .leftMouseUp { dragModeButtonDown = false }
    }

    private func postLeftDragged(to location: CGPoint, dx: Int64, dy: Int64) {
        guard let e = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDragged, mouseCursorPosition: location, mouseButton: .left) else { return }
        e.setIntegerValueField(.mouseEventButtonNumber, value: 0)
        e.setIntegerValueField(.mouseEventClickState, value: 1)
        e.setIntegerValueField(.mouseEventDeltaX, value: dx)
        e.setIntegerValueField(.mouseEventDeltaY, value: dy)
        e.setIntegerValueField(.eventSourceUserData, value: TrackpadGestureEngine.syntheticTag)
        e.post(tap: .cghidEventTap)
    }

    // MARK: - 侦测

    private func reportToInspector(type: CGEventType, event: CGEvent) {
        let kind: String
        var detail = ""
        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseUp, .rightMouseUp, .otherMouseUp:
            let n = buttonNumber(type: type, event: event)
            let isDown = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
            kind = isDown ? "down" : "up"
            let raw = event.getIntegerValueField(.mouseEventButtonNumber)
            detail = "\(n)|\(raw)"
        case .scrollWheel:
            kind = "scroll"
            let p = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
            let l = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
            let h = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
            detail = "\(p)|\(l)|\(h)"
        default:
            return
        }
        inspectorHandler?(InspectorEvent(time: Date(), kind: kind, detail: detail))
    }
}
