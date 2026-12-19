import AppKit

/// 按键 3 长按读秒时，显示在指针旁边的圆形进度圈。
/// 窗口不接收鼠标事件（不抢点击），不激活程序，跟随指针。
final class DragCountdownRing {
    static let shared = DragCountdownRing()

    private let size: CGFloat = 30
    private var panel: NSPanel?
    private let ringView = RingView(frame: NSRect(x: 0, y: 0, width: 30, height: 30))
    private var followTimer: Timer?

    private init() {}

    private func makePanel() -> NSPanel {
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: size, height: size),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = true
        p.contentView = ringView
        return p
    }

    /// 显示进度圈并把进度设为 0...1
    func show(progress: Double) {
        let p = panel ?? makePanel()
        panel = p
        ringView.progress = CGFloat(max(0, min(1, progress)))
        ringView.needsDisplay = true
        reposition()
        if !p.isVisible { p.orderFrontRegardless() }
        if followTimer == nil {
            let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.reposition() }
            RunLoop.main.add(t, forMode: .common)
            followTimer = t
        }
    }

    func hide() {
        followTimer?.invalidate()
        followTimer = nil
        panel?.orderOut(nil)
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    /// 放在指针右下方，靠近屏幕边缘时换到另一侧
    private func reposition() {
        guard let p = panel else { return }
        let m = NSEvent.mouseLocation
        let gap: CGFloat = 14
        var origin = NSPoint(x: m.x + gap, y: m.y - gap - size)
        let screen = NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? NSScreen.main
        if let f = screen?.frame {
            if origin.x + size > f.maxX { origin.x = m.x - gap - size }
            if origin.y < f.minY { origin.y = m.y + gap }
        }
        p.setFrameOrigin(origin)
    }

    private final class RingView: NSView {
        var progress: CGFloat = 0

        override func draw(_ dirtyRect: NSRect) {
            let lineWidth: CGFloat = 3.5
            let rect = bounds.insetBy(dx: lineWidth / 2 + 2, dy: lineWidth / 2 + 2)
            // 半透明底盘，保证在深浅背景上都看得见
            let disc = NSBezierPath(ovalIn: bounds.insetBy(dx: 0.5, dy: 0.5))
            NSColor.black.withAlphaComponent(0.35).setFill()
            disc.fill()

            let track = NSBezierPath(ovalIn: rect)
            track.lineWidth = lineWidth
            NSColor.white.withAlphaComponent(0.35).setStroke()
            track.stroke()

            guard progress > 0 else { return }
            let center = NSPoint(x: bounds.midX, y: bounds.midY)
            let radius = rect.width / 2
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: radius, startAngle: 90,
                          endAngle: 90 - 360 * progress, clockwise: true)
            arc.lineWidth = lineWidth
            arc.lineCapStyle = .round
            NSColor.systemBlue.setStroke()
            arc.stroke()
        }
    }
}
