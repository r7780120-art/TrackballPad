import AppKit

/// 「按键编号侦测」窗口：按下轨迹球的每个键，实时显示 macOS 收到的按键编号与扭球滚动量。
final class ButtonInspectorWindow: NSObject, NSWindowDelegate {
    static let shared = ButtonInspectorWindow()

    private var window: NSWindow?
    private var textView: NSTextView?
    private var summaryLabel: NSTextField?
    private var seenButtons: [Int: Int] = [:]
    /// 记录原始事件，切换语言时可以重新渲染日志
    private var events: [InspectorEvent] = []
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    func show() {
        if window == nil { build() }
        seenButtons = [:]
        events = []
        textView?.string = ""
        applyLanguage()
        append(introText)
        EventInterceptor.shared.inspectorActive = true
        EventInterceptor.shared.inspectorHandler = { [weak self] e in self?.record(e) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        updateSummary()
    }

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable],
                         backing: .buffered, defer: false)
        w.title = L("TrackballPad · 按键编号侦测", "TrackballPad · Button Number Inspector")
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.center()

        let content = NSView(frame: w.contentView!.bounds)
        content.autoresizingMask = [.width, .height]

        let summary = NSTextField(labelWithString: "")
        summary.frame = NSRect(x: 12, y: 380, width: 496, height: 32)
        summary.autoresizingMask = [.width, .minYMargin]
        summary.font = .systemFont(ofSize: 12)
        content.addSubview(summary)
        summaryLabel = summary

        let scroll = NSScrollView(frame: NSRect(x: 12, y: 12, width: 496, height: 362))
        scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let tv = NSTextView(frame: scroll.bounds)
        tv.isEditable = false
        tv.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        tv.autoresizingMask = [.width]
        scroll.documentView = tv
        content.addSubview(scroll)
        textView = tv

        w.contentView = content
        window = w
    }

    private var introText: String {
        L("请依次按下轨迹球的各个按键，并扭动滚球，观察下面显示的编号。\n",
          "Press each button on your trackball and twist the ball, then check the numbers shown below.\n")
    }

    private func applyLanguage() {
        window?.title = L("TrackballPad · 按键编号侦测", "TrackballPad · Button Number Inspector")
    }

    /// 语言或配置变化后刷新窗口文字，并用新语言重新渲染已记录的事件
    func configDidChange() {
        guard let w = window, w.isVisible else { applyLanguage(); return }
        applyLanguage()
        textView?.string = ""
        append(introText)
        for e in events { append(format(e)) }
        updateSummary()
    }

    private func format(_ e: InspectorEvent) -> String {
        let parts = e.detail.split(separator: "|").map(String.init)
        let kind: String
        var detail = ""
        switch e.kind {
        case "down", "up":
            kind = e.kind == "down" ? L("按下", "Down") : L("松开", "Up")
            if parts.count == 2 {
                detail = L("按键 \(parts[0])（CGEvent 原始编号 \(parts[1])）", "Button \(parts[0]) (raw CGEvent number \(parts[1]))")
            }
        case "scroll":
            kind = L("滚动/扭球", "Scroll/Twist")
            if parts.count == 3 {
                detail = L("垂直 \(parts[0]) px（行 \(parts[1])），水平 \(parts[2]) px",
                           "Vertical \(parts[0]) px (lines \(parts[1])), horizontal \(parts[2]) px")
            }
        default:
            kind = e.kind
            detail = e.detail
        }
        return "\(formatter.string(from: e.time))  \(kind)\t\(detail)\n"
    }

    private func record(_ e: InspectorEvent) {
        if e.kind == "down", let n = Int(e.detail.split(separator: "|").first ?? "") {
            seenButtons[n, default: 0] += 1
        }
        events.append(e)
        append(format(e))
        updateSummary()
    }

    private func updateSummary() {
        let parts = seenButtons.keys.sorted().map { n in L("按键 \(n) ×\(seenButtons[n] ?? 0)", "Button \(n) ×\(seenButtons[n] ?? 0)") }
        summaryLabel?.stringValue = parts.isEmpty ? L("尚未检测到按键", "No buttons detected yet")
            : L("已检测到：", "Detected: ") + parts.joined(separator: L("，", ", "))
    }

    private func append(_ s: String) {
        guard let tv = textView else { return }
        tv.textStorage?.append(NSAttributedString(string: s, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor.labelColor,
        ]))
        tv.scrollToEndOfDocument(nil)
    }

    func windowWillClose(_ notification: Notification) {
        EventInterceptor.shared.inspectorActive = false
        EventInterceptor.shared.inspectorHandler = nil
    }
}
