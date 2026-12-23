<div align="center">
  <img src="Resources/AppIcon.png" alt="TrackballPad 图标" width="128">

  <h1>TrackballPad</h1>

  <p><b>让轨迹球拥有妙控板的手感。</b><br>
  用 Kensington SlimBlade Pro 等多键轨迹球，模拟 macOS 妙控板的 1～4 指手势。</p>

  <p><a href="README.md">English</a> | <b>简体中文</b></p>
  <p><a href="#快速开始">快速开始</a> · <a href="#方案-a默认四指完整妙控板方案">按键方案</a> · <a href="#自定义配置">自定义配置</a> · <a href="#适配硬件">适配硬件</a> · <a href="#技术限制">技术限制</a></p>
</div>

---

## ✨ 亮点

- **纯 Swift，零第三方依赖**：只用 Swift + AppKit + CoreGraphics + Carbon，一条 `./build.sh` 即可编译，菜单栏常驻，不占 Dock。
- **原生跟手的妙控板手势**：`native_smooth` 模式直接注入 macOS 原生手势事件，切桌面、调度中心、缩放、旋转都跟着手实时滑动；如遇兼容问题可切换到最稳定的 `shortcut_trigger` 快捷键模式。
- **为多键轨迹球而生**：把「按几号键」对应成「几根手指」，按住 + 滚球相当于滑动，按住 + 扭球相当于旋转 / 捏合，短按 = 轻点。只产生水平滚动的滚环或扭球同样支持。
- **支持 macOS 26 与 macOS 27**：macOS 27 起 Dock 改读 CGEvent 内嵌的 IOHIDEvent，TrackballPad 通过内置的 **Private HID Bridge** 在运行时自动适配；私有接口不可用时自动退回快捷键方式。
- **可视化「按键绑定与设置」窗口（v1.2.0）**：在菜单栏打开 **按键绑定与设置…**，用 **＋ 录制添加** 直接录制单键或组合键（Beta），支持 **分应用配置**、**排除应用**、**自定义快捷键**、方案 **A** / **B** / **C** / **自定义** 切换以及 **导出 / 导入** JSON 配置备份。窗口里的修改先作为草稿，点右下角 **保存** 后才生效；未保存就关闭窗口会提示或恢复原样。
- **对角线滚球手势**：在上下左右 4 个方向基础上新增 **左上 / 右上 / 左下 / 右下** 斜向滚球绑定；在 `native_smooth` 模式下绑定缩放动作时可沿 45° 方向连续跟手捏合缩放。
- **权限状态锁定与一键检查更新**：菜单栏将 **辅助功能权限** 置顶于 **暂停手势** 上方。未授权时所有修改类控件自动置灰只读，但 **导出配置…** 保持可用以便更新前备份；**检查更新…** 显示当前版本号，并自动选择最快的更新源（GitCode / GitHub）显示实时进度窗口。
- **中英文双语界面**：在菜单栏 **语言** › **跟随系统** / **中文** / **English** 中切换，整个界面即时更新，无需重启。
- **三指拖移模式**：按住按键 3 并保持滚球不动，指针旁会出现进度圆圈，读满（默认 0.8 秒）后进入拖动模式。进入后可以松开按键 3，滚球即为拖动（窗口、文件、文字选区），再按一下按键 3 放下并退出。
- **按照 Apple 官方触控板手势调试**：手势映射参照 Apple 的 [Mac 触控板手势](https://support.apple.com/en-us/102482) 进行调试。
- **全局暂停 / 恢复快捷键**：随时按 **⌃⌘=**（`Control + Command + =`）暂停或恢复手势拦截。暂停期间，轨迹球的所有输入都会原样交给系统 / 驱动处理。

## 🖱️ 适配硬件

- **主要测试设备：Kensington SlimBlade Pro**：4 个独立按键 + 轨迹球 + 水平扭球滚动。三套预设都是围绕它设计的。
- **架构上是通用的**：TrackballPad 不绑定具体型号，只依赖标准的鼠标按键、移动和滚动事件。任何兼容 macOS、能发出这些事件的多键轨迹球或鼠标（2、3、4、5 键及以上），都可以用内置的 **按键绑定与设置** 录制功能来适配：逐个录制实体按键，再为它选择动作。只产生水平滚动的滚环或扭球也能正常使用。
- **如实说明测试情况**：目前只在 **Kensington SlimBlade Pro** 上做过实机测试，因为手头只有这一款。其他设备原理上可以使用，但尚未验证。
- **其他轨迹球 / 多键鼠标**（例如 Kensington Expert Mouse 等）。需要注意：
  - 方案 A 的四指完整布局需要 **4 个独立按键**；
  - 扭球旋转（以及方案 B / C 的扭球缩放）需要设备提供**滚轮 / 扭球滚动**输入；按键较少的设备可以改用方案 B，或自行删减映射。
- **欢迎贡献**：如果你的轨迹球不能直接使用，可以先用内置的 **按键编号侦测** 窗口查看各按键的编号，然后欢迎提交 [Issue](https://github.com/r7780120-art/TrackballPad/issues) 或 **Pull Request**，一起添加预设、改进硬件兼容性！

- **厂商驱动软件**：如果 Kensington Konnect、KensingtonWorks、Konductor 等厂商软件把按键 3 / 4 改成了宏、快捷键或「禁用」，TrackballPad 就收不到标准的鼠标按键事件。请在厂商软件中把这些按键恢复为**标准鼠标按键**（如中键 / 第 4 键），TrackballPad 才能拦截它们。

## 🎛️ 方案 A（默认：四指完整妙控板方案）

按「几指就按几号键」的方式，完整还原妙控板的操作逻辑。TrackballPad 是按照 Apple 官方文档 [Mac 触控板手势](https://support.apple.com/en-us/102482)（Trackpad gestures）进行调试的。

| 按键 | 对应 | 操作 | 效果 |
|---|---|---|---|
| **按键 1** | 单指 | 短按 / 按住拖动 | 左键点击 / 拖拽 |
| **按键 2** | 双指 | 短按 | 右键 |
| | | 快速双击 | **智能缩放**（放大 / 还原） |
| | | 按住 + 向左短滚 / 向右滚球 | 后退 / 前进 |
| | | 按住 + 向左滚球持续较久（默认 270 ms）再松手 | **通知中心** |
| | | 按住 + 右上 / 左下滚球 | **双指缩放**（右上放大、左下缩小） |
| | | 按住 + 扭球 | **双指旋转**（连续跟手） |
| **按键 3** | 三指 | 短按 | **查词典 / 预览链接**（⌃⌘D） |
| | | 按住 + 左右滚球 | 左右切换桌面 |
| | | 按住 + 右上滚球 | 显示桌面 |
| | | 按住 + 左下滚球 | 启动台 |
| | | 按住且滚球不动，直到圆圈读满（默认 0.8 秒） | **拖动模式**（近似三指拖移） |
| **按键 4** | 四指 | 短按 | 无（可自行绑定，例如鼠标中键） |
| | | 按住 + 向上滚球 | 调度中心 |
| | | 按住 + 向下滚球 | 应用窗口（App Exposé） |
| | | 按住 + 左右滚球 | 左右切换桌面 / 全屏应用 |

**拖动模式（按键 3）：** 按住按键 3 并保持滚球不动，指针旁的圆圈开始读秒（默认 0.8 秒，可用 **三指拖移读秒** 拉条调整）。读满后进入拖动模式：此时可以松开按键 3，滚球就会像按住鼠标左键一样拖动指针下的内容。再按一下按键 3 放下并退出拖动模式，这一下不会触发查词典。读满前松开按键 3 = 普通短按（查词典）；读满前滚球 = 取消圆圈，照常执行按键 3 原来的滑动手势。拖动过程中按下按键 3 以外的任意按键，会先放下并退出拖动模式，再执行该按键原本的动作。

> 💡 双击按键 2 的判定窗口为 180 ms，因此单击右键会多等约 0.18 秒来判断是否双击。介意的话可以把智能缩放改绑到按键 4 短按。

### 其他预设

- **方案 B · 单键极简流**（`B_single_button`）：按键 2 短按 = 右键，按住拖动 = 三指手势（上 = 调度中心、下 = 应用窗口、左右 = 切桌面），按住扭球 = 缩放；按键 3 短按 = 中键，拖动上 / 下 = 显示桌面 / 启动台；按键 4 拖动左 / 右 = 后退 / 前进。
- **方案 C · 双上键分层**（`C_dual_top_layered`）：按键 1 / 2 保持普通左键 / 右键；按键 3（通常左上）短按 = 中键，按住滚球 = 三指手势；按键 4（通常右上）按住滚球上 / 下 = 显示桌面 / 启动台，左 / 右 = 后退 / 前进，扭球 = 缩放。

在菜单栏图标 › **预设方案** 中随时切换。

## 🚀 快速开始

### 下载预编译版本

在 [GitHub Releases](https://github.com/r7780120-art/TrackballPad/releases) 下载最新的 `TrackballPad-vX.Y.Z-macOS-arm64.zip`，解压后把 `TrackballPad.app` 移到「应用程序」（`/Applications`）。预编译版本适用于 **Apple Silicon（arm64）** Mac，采用本地签名（ad-hoc），未经过 Apple 公证。

如果 macOS Gatekeeper 提示无法打开，可在终端执行：

```bash
xattr -cr /Applications/TrackballPad.app
```

或者在 **系统设置 › 隐私与安全性** 中允许打开。然后按下面的步骤授予辅助功能权限。

### 从源码编译

需要 macOS 12 或更高版本，以及 Xcode 或 Xcode 命令行工具（`xcode-select --install`）：

```bash
git clone https://github.com/r7780120-art/TrackballPad.git
cd TrackballPad
./build.sh                                  # 生成 ./dist-app/TrackballPad.app
cp -R dist-app/TrackballPad.app /Applications/
open /Applications/TrackballPad.app
```

编译脚本会自动用 `Resources/AppIcon.png` 生成应用图标，并进行本地签名（ad-hoc）。

### 权限设置

1. 首次启动时 macOS 会请求权限。请在系统设置中为 **TrackballPad** 打开授权：
   - **macOS 26 及以前**：系统设置 › 隐私与安全性 › **辅助功能**
   - **macOS 27**：原来的「辅助功能」已更名为 **隐私与安全性 › 设备控制和数据访问**
2. 未授权时程序每 2 秒自动重试，授权后无需重启。菜单栏图标中会显示当前权限状态。
3. 每次重新编译后签名会变化，如果手势突然失效，把 TrackballPad 的权限开关**关掉再打开**一次即可。
4. 菜单栏 › **按键绑定与设置…**，点 **＋ 录制添加** 后按下轨迹球上的实体键即可添加，再为它选择动作。也可以打开 **按键编号侦测** 窗口，依次按下各个按键查看编号（1 = 左键，2 = 右键，3 / 4 = 其他按键）。
5. 随时按 **⌃⌘=**（`Control + Command + =`）暂停或恢复手势。

> 💡 **应用窗口（App Exposé）没有反应？** 系统需要开启对应的触控板手势。可在终端执行：
> ```bash
> defaults write com.apple.dock showAppExposeGestureEnabled -bool true
> killall Dock
> ```

## ⚙️ 自定义配置

配置文件位于：

```
~/Library/Application Support/TrackballPad/config.json
```

首次启动自动生成。直接编辑并保存即可**自动重新加载**，也可以用菜单栏 › **重新加载配置**。「按键绑定与设置」窗口里的修改要点 **保存** 才生效，未保存就关闭窗口会丢弃。

| 字段 | 默认值 | 说明 |
|---|---|---|
| `activePreset` | `A_four_finger_full` | 当前方案：`A_four_finger_full` / `B_single_button` / `C_dual_top_layered`，手动修改按键后显示为 `custom` |
| `gestureEngine` | `native_smooth` | `native_smooth`（原生跟手动画）或 `shortcut_trigger`（快捷键触发，最稳定） |
| `doubleTapIntervalMs` | `180` | 判定「短按两下」的最长间隔（毫秒），只影响配置了 `doubleTapAction` 的按键 |
| `chordSimultaneousWindowMs` | `60` | 组合键同时按下的判定窗口（毫秒，范围 0～5000） |
| `rotationSensitivity` | `1.0` | 双指旋转灵敏度；填**负数**可反转旋转方向 |
| `longLeftSwipeDurationMs` | `270` | 左滚动作是「后退」时，向左滚球持续多少毫秒再松手改为打开通知中心而不是后退（范围 200～1500） |
| `threeFingerDragHoldSeconds` | `0.8` | 按住按键 3 且滚球不动多少秒后圆圈读满、进入拖动模式（范围 0.3～3.0） |
| `dragThresholdPx` | `18` | 按住后移动超过多少像素才算滚球手势，否则算短按 |
| `swipeSensitivity` | `1.0` | 滑动灵敏度 |
| `zoomSensitivity` | `1.0` | 缩放灵敏度 |
| `fullSwipeDistancePx` | `320` | 大约滚动多少像素完成一次桌面切换 |
| `scrollTriggerTicks` | `3` | 快捷键模式下扭球累计多少触发一次缩放 |
| `lockCursorDuringGesture` | `true` | 手势期间指针保持不动 |
| `naturalSwipeDirection` | `true` | 滑动方向反了就改成 `false` |
| `excludedBundleIds` | `[]` | 自动暂停手势拦截的应用 Bundle ID 列表 |
| `appProfiles` | `[]` | 按应用 Bundle ID 覆盖的专属按键绑定 |
| `language` | `system` | 界面语言：`system`（跟随系统）、`zh`（中文）或 `en`（English） |

每个按键可配置：`shortPressAction`、`doubleTapAction`、`dragUp` / `dragDown` / `dragLeft` / `dragRight` / `dragUpLeft` / `dragUpRight` / `dragDownLeft` / `dragDownRight`（按住 + 滚球）、`holdScrollUp` / `holdScrollDown`（按住 + 扭球），以及可选的 `chordButtons`（组合键）和 `customShortcuts`（自定义快捷键）。

可用动作：`none`、`passthrough`、`left_click`、`right_click`、`middle_click`、`spaces_left`、`spaces_right`、`mission_control`、`app_expose`、`show_desktop`、`launchpad`、`notification_center`、`back`、`forward`、`zoom_in`、`zoom_out`、`smart_zoom`、`rotate`、`look_up`、`custom_shortcut`。

## 🔧 实现说明

- 通过 `CGEventTap` 拦截按键、移动和滚轮事件，状态机为 `idle → pressed → draggingGesture`。
- 配置了手势的按键按下时先拦截；松手时若未超过阈值，则补发原本的点击。补发事件带有 `eventSourceUserData` 标记，不会被重复拦截。
- 未配置手势的按键（如左键）完全放行，不影响正常点击和拖拽。
- 原生 DockSwipe：macOS 26 及以前使用 CGEvent 私有字段（事件类型 29 + 30，字段 110 / 123 / 124 / 132 等）；macOS 27 起改用 Private HID Bridge，通过 `IOHIDEventCreate` 与 `SLEventSetIOHIDEvent` 构造内嵌 IOHIDEvent 的事件。
- 缩放使用 Magnify 事件（类型 29，子类型 8）；旋转使用 Rotation 事件（子类型 5）；智能缩放使用 ZoomToggle 事件（子类型 22）；前进 / 后退使用导航轻扫事件（子类型 16）；查词典发送 ⌃⌘D。
- 通知中心通过模拟点击菜单栏右上角的日期时间打开。

## ⚠️ 技术限制

TrackballPad 完全运行在**用户空间**：通过 `CGEventTap` 拦截输入，再合成 macOS `CGEvent`、私有 `IOHIDEvent` 以及 SkyLight 手势事件来模拟妙控板。它**不是**内核扩展，也**不是** DriverKit 虚拟妙控板驱动。因此有以下实际限制：

- **部分场景无法生效**：锁屏界面、登录窗口、管理员授权（提权）弹窗中不生效；macOS 开启**安全输入（Secure Input）**时（例如正在密码框中输入）也可能无法拦截按键。
- **需要权限**：必须授予 macOS 辅助功能权限（macOS 27 中文界面已更名为「隐私与安全性 → 设备控制和数据访问」）。重新编译后签名会变化，需要把权限开关**关掉再打开**一次。
- **依赖私有接口**：`native_smooth` 模式依赖未公开的 macOS HID / DockSwipe 事件字段，未来的 macOS 大版本更新可能导致跟手手势失效；此时可切换到内置的 `shortcut_trigger` 快捷键模式。
- **不是真正的多点触控硬件**：无法模拟 Force Touch 或触控板的多点触控表面。查词典通过 macOS 的 `Control + Command + D` 快捷键实现；双指双击智能缩放会让按键 2 的右键多出一个可配置的判定窗口（约 180 ms，由 `doubleTapIntervalMs` 控制）。

## 🙏 致谢

私有手势事件格式与 macOS 27 HID 适配的思路，参考了开源项目 [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix) 的公开实现，感谢其作者与社区。

## ™️ 商标声明

TrackballPad 是独立项目，与 Apple Inc. 和 Kensington 没有隶属、认可或赞助关系。Apple、macOS、妙控板（Magic Trackpad）、调度中心、启动台、Kensington、SlimBlade Pro、Expert Mouse、KensingtonWorks、Kensington Konnect 和 Konductor 均为其各自权利人的商标，此处仅用于说明兼容对象和本项目所模拟的手势。

## 📄 许可证

[MIT License](LICENSE) © 2026 r7780120-art
