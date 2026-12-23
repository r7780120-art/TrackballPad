import Foundation

/// 界面语言设置
enum AppLanguage: String, Codable, CaseIterable {
    case system
    case zh
    case en
}

/// 轻量双语辅助：根据 config.language 返回中文或英文
enum L10n {
    static var isChinese: Bool {
        switch ConfigManager.shared.config.language {
        case .zh: return true
        case .en: return false
        case .system:
            return Locale.preferredLanguages.first?.hasPrefix("zh") == true
        }
    }

    /// L("中文", "English")
    static func t(_ zh: String, _ en: String) -> String {
        isChinese ? zh : en
    }
}

@inline(__always) func L(_ zh: String, _ en: String) -> String { L10n.t(zh, en) }

extension GestureAction {
    var displayName: String {
        guard !L10n.isChinese else { return chineseName }
        switch self {
        case .none: return "None"
        case .passthrough: return "Default"
        case .leftClick: return "Left Click"
        case .rightClick: return "Right Click"
        case .middleClick: return "Middle Click"
        case .spacesLeft: return "Space to the Left"
        case .spacesRight: return "Space to the Right"
        case .missionControl: return "Mission Control"
        case .appExpose: return "App Exposé"
        case .showDesktop: return "Show Desktop"
        case .launchpad: return "Launchpad"
        case .notificationCenter: return "Notification Center"
        case .back: return "Back"
        case .forward: return "Forward"
        case .zoomIn: return "Zoom In"
        case .zoomOut: return "Zoom Out"
        case .smartZoom: return "Smart Zoom"
        case .rotate: return "Rotate"
        case .lookUp: return "Look Up"
        case .customShortcut: return "Custom Shortcut…"
        }
    }
}

extension PresetID {
    var displayName: String {
        guard !L10n.isChinese else { return chineseName }
        switch self {
        case .aFourFingerFull: return "Preset A: Four-Button 1/2/3/4-Finger Trackpad Mapping (Recommended)"
        case .bSingleButton: return "Preset B: Single-Button Minimal (Right-Click Hold & Drag)"
        case .cDualTopLayered: return "Preset C: Two Top Buttons, Layered"
        case .custom: return "Custom"
        }
    }

    var shortDisplayName: String {
        switch self {
        case .aFourFingerFull: return L("方案 A：四键妙控板全映射", "Preset A: Four-Button Trackpad Mapping")
        case .bSingleButton: return L("方案 B：单键极简流", "Preset B: Single-Button Minimal")
        case .cDualTopLayered: return L("方案 C：双上键分层", "Preset C: Two Top Buttons, Layered")
        case .custom: return L("自定义", "Custom")
        }
    }
}

extension GestureEngineMode {
    var displayName: String {
        switch self {
        case .nativeSmooth: return L("原生跟手动画", "Native Smooth Animation")
        case .shortcutTrigger: return L("快捷键触发", "Keyboard Shortcut Trigger")
        }
    }
}

extension PresetLibrary {
    /// 内置预设按键名称的中英对照；用户自己改过的名称原样显示
    static let builtInLabelTranslations: [(zh: String, en: String)] = [
        ("单指：左键", "One Finger: Left Click"),
        ("双指：右键 / 智能缩放 / 前进后退 / 缩放 / 旋转", "Two Fingers: Right Click / Smart Zoom / Back & Forward / Zoom / Rotate"),
        ("三指手势（短按 = 查词典 / 预览链接）", "Three-Finger Gestures (Short Press = Look Up)"),
        ("四指手势", "Four-Finger Gestures"),
        ("左键", "Left Click"),
        ("右键（长按拖动 = 三指手势）", "Right Click (Hold & Drag = Three-Finger Gestures)"),
        ("按键 3（中键 / 显示桌面 / 启动台）", "Button 3 (Middle Click / Show Desktop / Launchpad)"),
        ("按键 4（前进 / 后退）", "Button 4 (Forward / Back)"),
        ("左下（左键）", "Bottom Left (Left Click)"),
        ("右下（右键）", "Bottom Right (Right Click)"),
        ("左上（三指手势）", "Top Left (Three-Finger Gestures)"),
        ("右上（四指 / 双指手势）", "Top Right (Four-Finger / Two-Finger Gestures)"),
    ]

    /// 显示用的按键名称（内置默认名称按当前语言显示）
    static func displayLabel(_ label: String, buttonNumber: Int) -> String {
        if label.isEmpty { return L("按键 \(buttonNumber)", "Button \(buttonNumber)") }
        for pair in builtInLabelTranslations where pair.zh == label || pair.en == label {
            return L(pair.zh, pair.en)
        }
        // 录制添加时自动生成的「按键 N」/「Button N」
        for prefix in ["按键 ", "Button "] where label.hasPrefix(prefix) {
            let rest = label.dropFirst(prefix.count)
            if let n = Int(rest) { return L("按键 \(n)", "Button \(n)") }
        }
        return label
    }

    static func localizedSummary(for preset: PresetID) -> String {
        guard !L10n.isChinese else { return summary(for: preset) }
        switch preset {
        case .aFourFingerFull:
            return """
            Preset A: Four-Button 1/2/3/4-Finger Trackpad Mapping (Recommended)
            · Button 1: one-finger left click
            · Button 2 (two fingers): short press = right click; double tap = Smart Zoom; hold + roll left briefly / right = two-finger Back / Forward; hold + roll left for longer then release = Notification Center; hold + roll up-right/down-left = pinch zoom (up-right to zoom in, down-left to zoom out); hold + twist = two-finger rotate
            · Button 3 (three fingers): short press = Look Up; hold + roll = left/right switch Spaces, up-right = Show Desktop, down-left = Launchpad
            · Button 4 (four fingers): hold + roll = left/right switch Spaces / full-screen apps, up = Mission Control, down = App Exposé
            """
        case .bSingleButton:
            return """
            Preset B: Single-Button Minimal (Right-Click Hold & Drag)
            · Button 1: left click
            · Button 2: short press = normal right click; hold and drag: up = Mission Control, down = App Exposé, left/right = switch Spaces; hold + twist = two-finger zoom
            · Button 3: short press = middle click; drag up = Show Desktop, down = Launchpad
            · Button 4: drag left = Back, right = Forward
            """
        case .cDualTopLayered:
            return """
            Preset C: Two Top Buttons, Layered
            · Buttons 1 / 2: normal left / right click
            · Button 3 (usually top left): short press = middle click; hold + roll = three-finger gestures (left/right switch Spaces, up = Mission Control, down = App Exposé)
            · Button 4 (usually top right): hold + roll: up = Show Desktop, down = Launchpad, left/right = Back / Forward; hold + twist = two-finger zoom
            """
        case .custom:
            return "Custom: edit the buttons in config.json, or use the Key Binding & Settings window."
        }
    }
}
