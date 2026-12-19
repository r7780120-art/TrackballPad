import AppKit

/// 「按键编号侦测」窗口：按下轨迹球的每个键，实时显示 macOS 收到的按键编号与扭球滚动量。
final class ButtonInspectorWindow: NSObject, NSWindowDelegate {
    static let shared = ButtonInspectorWindow()

    private var window: NSWindow?
    private var textView: NSTextView?
    private var summaryLabel: NSTextField?
    private var seenButtons: [Int: Int] = [:]
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    func show() {
        if window == nil { build() }
        seenButtons = [:]
        textView?.string = ""
        append("请依次按下轨迹球的 4 个按键，并扭动滚球，观察下面显示的编号。\n")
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
        w.title = "TrackballPad · 按键编号侦测"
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

    private func record(_ e: InspectorEvent) {
        if e.kind == "按下", let r = e.detail.split(separator: " ").dropFirst().first, let n = Int(r) {
            seenButtons[n, default: 0] += 1
        }
        append("\(formatter.string(from: e.time))  \(e.kind)\t\(e.detail)\n")
        updateSummary()
    }

    private func updateSummary() {
        let parts = seenButtons.keys.sorted().map { "Button \($0) ×\(seenButtons[$0] ?? 0)" }
        summaryLabel?.stringValue = parts.isEmpty ? "尚未检测到按键" : "已检测到：" + parts.joined(separator: "，")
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
