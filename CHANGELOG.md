# Changelog / 更新日志

All notable changes to TrackballPad are documented in this file.  
TrackballPad 的所有重要更新均记录在此文件中。

## v1.2.0 (2026-12-23)

### 简体中文

**新增**
- **对角线滚球手势**（左上 / 右上 / 左下 / 右下）：±22.5° 斜向扇区判定（仅在绑定了动作时生效）；在 `native_smooth` 模式下绑定放大/缩小时，可沿 45° 方向连续跟手捏合缩放。
- **组合键支持（Beta）**：支持多键组合触发，可配置组合键同时窗口 `chordSimultaneousWindowMs`（默认 `60 ms`）。
- **分应用专属配置**（`appProfiles`）与 **排除应用**（`excludedBundleIds`）管理。
- **自定义快捷键动作**（`custom_shortcut`）：支持在设置窗口中直接录制任意快捷键。
- **配置备份**：底部栏新增 **导出配置… / 导入配置…**（JSON 格式）。
- **版本号显示**：在设置窗口标题栏和菜单栏 **检查更新…** 中显示当前版本号。
- **自动更新界面优化**（`UpdateManager`）：自动竞速选择最快更新源（GitCode / GitHub）并直接显示实时进度窗口，跳过多余确认弹窗；已是最新时弹出提示窗口。
- **纯文本 base64 更新包支持**（`TrackballPad.app.zip.b64.txt`）：兼容国内镜像的文本直链下载，本地解码后强校验 SHA-256 与代码签名。

**变更**
- **预设 A 默认布局更新**：按键 2 双指缩放改为 **按住 + 右上 / 左下滚球**；按键 3 显示桌面 / 启动台改为 **按住 + 右上 / 左下滚球**；按键 4 调度中心 / 应用窗口改为 **按住 + 上 / 下滚球**。
- **底部保存栏**：移除右上角保存流程，统一使用底部栏（**放弃更改 / 保存 / 导出配置… / 导入配置…**），关闭前有未保存提示。
- **辅助功能权限体验**：将 **辅助功能权限** 移至菜单栏最上方（暂停手势之上）；未授权时所有修改控件置灰只读，顶部显示精简提示；**导出配置…** 保持可用并附带「更新前建议导出配置。」提示。
- 移除录制按键未授权弹窗中多余的手动输入编号提示。

**修复**
- 严格配对拦截按键的按下与抬起事件（`activeButtons`、`heldButtons`、`swallowedDownButtons`），避免卡键。
- 进入组合键分支时正确取消拖动模式读秒定时器。

### English

**Added**
- **Diagonal roll gestures** (`dragUpLeft`, `dragUpRight`, `dragDownLeft`, `dragDownRight`) with ±22.5° diagonal sector detection (active only when bound). Continuous smooth pinch zoom along the 45° diagonal vector when bound to Zoom In / Zoom Out in `native_smooth` mode.
- **Chord (combo button) support (Beta)** with configurable `chordSimultaneousWindowMs` (default `60 ms`).
- **Per-app profiles** (`appProfiles`) and **excluded apps** (`excludedBundleIds`) management in the settings window.
- **Custom keyboard shortcut actions** (`custom_shortcut`) with inline shortcut recording.
- **Export / Import** JSON configuration backup buttons in the footer bar.
- **Version number display** in the settings window title and menu bar **Check for Updates…** item.
- **Streamlined auto-update UI** (`UpdateManager`): auto-selects the fastest source (GitCode / GitHub) with a live progress window, skips extra confirmation dialogs, and shows an "Up to date" alert when already on the latest version.
- **Base64 text update package support** (`TrackballPad.app.zip.b64.txt`) for domestic mirror compatibility, decoded locally before SHA-256 and signature verification.

**Changed**
- **Preset A default layout updated**: Button 2 pinch zoom moved to **Hold + Roll Up-Right / Down-Left**; Button 3 Show Desktop / Launchpad moved to **Hold + Roll Up-Right / Down-Left**; Button 4 Mission Control / App Exposé moved to **Hold + Roll Up / Down**.
- **Bottom Save bar**: replaced the top-right Save flow with a dedicated bottom bar (**Revert** / **Save** / **Export…** / **Import…**) with close-with-unsaved confirmation.
- **Accessibility permission UX**: moved **Accessibility** to the top of the menu bar above **Pause Gestures**. Settings are read-only and grayed out until permission is granted, with a concise top warning banner. **Export…** remains enabled with a backup tip (`Tip: Export settings before updating.`).
- Removed the redundant manual-button-number note from the capture permission alert.

**Fixed**
- Strict down/up pairing for intercepted buttons (`activeButtons`, `heldButtons`, `swallowedDownButtons`) to prevent stuck clicks.
- Cancel drag-mode countdown cleanly when transitioning into a chord.

## v1.1.0

- **中文**：新增三指拖移拖动模式（`threeFingerDragHoldSeconds`）、向左长滚打开通知中心（`longLeftSwipeDurationMs`）、保存流程与商标非隶属声明。
- **English**: Added three-finger drag mode (`threeFingerDragHoldSeconds`), long left-roll Notification Center trigger (`longLeftSwipeDurationMs`), Settings Save workflow, and trademark/non-affiliation notice.

## v1.0.0

- **中文**：首个正式版本，支持原生跟手妙控板手势、快捷键兼容模式、预设 A/B/C、按键绑定设置窗口、中英文双语界面与全局暂停快捷键（`⌃⌘=`）。
- **English**: Initial release with native smooth trackpad gestures, shortcut fallback, Preset A/B/C, key binding settings window, bilingual UI (English / Chinese), and global pause shortcut (`⌃⌘=`).
