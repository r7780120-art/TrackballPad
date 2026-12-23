import Foundation

/// 内置的 3 套中文配置方案。
///
/// 按键编号说明：macOS 收到的按键编号从 0 开始（0=左键、1=右键、2=中键、3=第4键、4=第5键），
/// 这里统一换算成 1 起算：1=左键、2=右键、3=按键3、4=按键4。
/// SlimBlade Pro 的“左上/右上”具体对应 3 还是 4，请用菜单里的「按键编号侦测」确认后再调整 config.json。
///
/// 方案说明：方案 A = 四键 1/2/3/4 指妙控板全映射（默认，原方案 C 并补齐妙控板手势）；
/// 方案 C = 双上键分层（原方案 A）。
enum PresetLibrary {

    static let builtIn: [PresetID] = [.aFourFingerFull, .bSingleButton, .cDualTopLayered]

    static func buttons(for preset: PresetID) -> [ButtonMapping] {
        switch preset {
        case .aFourFingerFull:
            return presetA()
        case .bSingleButton:
            return presetB()
        case .cDualTopLayered, .custom:
            return presetC()
        }
    }

    static func summary(for preset: PresetID) -> String {
        switch preset {
        case .aFourFingerFull:
            return """
            方案 A：四键 1/2/3/4 指妙控板全映射（推荐）
            · 按键 1：单指左键
            · 按键 2（双指）：短按 = 右键；短按两下 = 智能缩放；按住 + 左右短距离滚球 = 双指前进 / 后退；按住 + 向左滚球持续较久再松手 = 通知中心；按住 + 右上 / 左下滚球 = 双指捏合缩放（右上放大、左下缩小）；按住 + 扭球 = 双指旋转
            · 按键 3（三指）：短按 = 查词典 / 预览链接；按住滚球 = 左右切桌面、右上 = 显示桌面、左下 = 启动台
            · 按键 4（四指）：按住滚球 = 左右切桌面 / 全屏应用、上 = 调度中心、下 = 应用窗口
            """
        case .bSingleButton:
            return """
            方案 B：单键极简流（右键长按拖动）
            · 按键 1：左键
            · 按键 2：短按 = 正常右键；按住拖动，上 = 调度中心、下 = 应用窗口、左右 = 切桌面；按住扭球 = 双指缩放
            · 按键 3：短按 = 中键；拖动上 = 显示桌面、下 = 启动台
            · 按键 4：拖动左 = 后退、右 = 前进
            """
        case .cDualTopLayered:
            return """
            方案 C：双上键分层
            · 按键 1 / 2：保持正常左键 / 右键
            · 按键 3（通常左上）：短按 = 中键；按住 + 滚球 = 三指手势（左右跟手切桌面、上 = 调度中心、下 = 应用窗口）
            · 按键 4（通常右上）：按住 + 滚球，上 = 显示桌面、下 = 启动台、左右 = 网页后退 / 前进；按住扭球 = 双指缩放
            """
        case .custom:
            return "自定义：直接编辑 config.json 里的 buttons。"
        }
    }

    // MARK: 方案 A（四键 1/2/3/4 指妙控板全映射）

    private static func presetA() -> [ButtonMapping] {
        [
            ButtonMapping(buttonNumber: 1, label: "单指：左键", shortPressAction: .passthrough),
            ButtonMapping(buttonNumber: 2, label: "双指：右键 / 智能缩放 / 前进后退 / 缩放 / 旋转",
                          shortPressAction: .rightClick,
                          dragLeft: .back,
                          dragRight: .forward,
                          dragUpRight: .zoomIn,
                          dragDownLeft: .zoomOut,
                          holdScrollUp: .rotate,
                          holdScrollDown: .rotate,
                          doubleTapAction: .smartZoom),
            ButtonMapping(buttonNumber: 3, label: "三指手势（短按 = 查词典 / 预览链接）",
                          shortPressAction: .lookUp,
                          dragLeft: .spacesLeft,
                          dragRight: .spacesRight,
                          dragUpRight: .showDesktop,
                          dragDownLeft: .launchpad),
            ButtonMapping(buttonNumber: 4, label: "四指手势",
                          shortPressAction: .none,
                          dragUp: .missionControl,
                          dragDown: .appExpose,
                          dragLeft: .spacesLeft,
                          dragRight: .spacesRight),
        ]
    }

    // MARK: 方案 B

    private static func presetB() -> [ButtonMapping] {
        [
            ButtonMapping(buttonNumber: 1, label: "左键", shortPressAction: .passthrough),
            ButtonMapping(buttonNumber: 2, label: "右键（长按拖动 = 三指手势）",
                          shortPressAction: .rightClick,
                          dragUp: .missionControl,
                          dragDown: .appExpose,
                          dragLeft: .spacesLeft,
                          dragRight: .spacesRight,
                          holdScrollUp: .zoomIn,
                          holdScrollDown: .zoomOut),
            ButtonMapping(buttonNumber: 3, label: "按键 3（中键 / 显示桌面 / 启动台）",
                          shortPressAction: .middleClick,
                          dragUp: .showDesktop,
                          dragDown: .launchpad),
            ButtonMapping(buttonNumber: 4, label: "按键 4（前进 / 后退）",
                          shortPressAction: .none,
                          dragLeft: .back,
                          dragRight: .forward),
        ]
    }

    // MARK: 方案 C（双上键分层，原方案 A）

    private static func presetC() -> [ButtonMapping] {
        [
            ButtonMapping(buttonNumber: 1, label: "左下（左键）", shortPressAction: .passthrough),
            ButtonMapping(buttonNumber: 2, label: "右下（右键）", shortPressAction: .passthrough),
            ButtonMapping(buttonNumber: 3, label: "左上（三指手势）",
                          shortPressAction: .middleClick,
                          dragUp: .missionControl,
                          dragDown: .appExpose,
                          dragLeft: .spacesLeft,
                          dragRight: .spacesRight),
            ButtonMapping(buttonNumber: 4, label: "右上（四指 / 双指手势）",
                          shortPressAction: .none,
                          dragUp: .showDesktop,
                          dragDown: .launchpad,
                          dragLeft: .back,
                          dragRight: .forward,
                          holdScrollUp: .zoomIn,
                          holdScrollDown: .zoomOut),
        ]
    }
}
