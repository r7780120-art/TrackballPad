<div align="center">
  <img src="Resources/AppIcon.png" alt="TrackballPad icon" width="128">

  <h1>TrackballPad</h1>

  <p><b>Give your trackball the feel of a Magic Trackpad.</b><br>
  Turn a multi-button trackball such as the Kensington SlimBlade Pro into a macOS trackpad with 1–4 finger gestures.</p>

  <p><b>English</b> | <a href="README_CN.md">简体中文</a></p>
  <p><a href="#quick-start">Quick Start</a> · <a href="#preset-a-default-full-four-finger-trackpad-layout">Presets</a> · <a href="#configuration">Configuration</a> · <a href="#supported-hardware">Supported Hardware</a> · <a href="#technical-limitations">Limitations</a></p>
</div>

---

## ✨ Highlights

- **Pure Swift, zero third-party dependencies.** Built with Swift, AppKit, CoreGraphics and Carbon only; one `./build.sh` compiles it. Lives in the menu bar, never in the Dock.
- **Native, finger-following trackpad gestures.** The `native_smooth` engine injects macOS's native gesture events, so switching Spaces, Mission Control, zoom and rotation follow your hand in real time. The `shortcut_trigger` engine is the most compatible fallback.
- **Designed for multi-button trackballs.** Button *N* acts like *N* fingers: hold + roll the ball to swipe, hold + twist the ball to rotate or pinch, and a short press counts as a tap. Scroll rings or twist controls that report horizontal scrolling are supported as well.
- **Supports macOS 26 and macOS 27.** From macOS 27 the Dock reads an IOHIDEvent embedded in the CGEvent; TrackballPad adapts at runtime through its built-in **Private HID Bridge**, and falls back to shortcuts if private APIs are unavailable.
- **Visual Key Binding & Settings window (v1.2.0).** Open **Key Binding & Settings…** from the menu bar to record physical buttons or button chords (Beta) with **+ Record & Add**, configure **per-app profiles** and **excluded apps**, bind **custom keyboard shortcuts**, switch between Presets **A** / **B** / **C** / **Custom**, and **Export / Import** JSON backups. Edits are kept as a draft until you click **Save** at the bottom right; closing without saving prompts or reverts.
- **Diagonal roll gestures.** Bind **Hold + Roll Up-Left / Up-Right / Down-Left / Down-Right** in addition to the 4 cardinal directions. Diagonal pinch zoom tracks smoothly along the 45° vector in `native_smooth` mode.
- **Permission-aware read-only mode & streamlined updates.** The menu bar places **Accessibility** at the top above **Pause Gestures**. Until Accessibility is granted, settings are view-only while **Export…** stays enabled for backups. **Check for Updates…** displays the current version and auto-selects the fastest source (GitCode / GitHub) with a live progress window.
- **Bilingual interface (English / Chinese).** Switch from the menu bar via **Language** › **Follow System** / **中文** / **English**; the whole interface updates instantly without restarting.
- **Three-finger drag mode.** Hold Button 3 with the ball still: a progress ring appears beside the pointer, and when it fills (default 0.8 s) drag mode starts. After that you can release Button 3: rolling the ball drags (windows, files, text selections), and pressing Button 3 again drops and exits.
- **Tuned against Apple's Trackpad gestures.** The gesture mapping follows the [Trackpad gestures on Mac](https://support.apple.com/en-us/102482) documented by Apple.
- **Global pause / resume shortcut.** Press **⌃⌘=** (`Control + Command + =`) at any time to pause or resume gesture interception. While paused, all trackball input passes through untouched as normal system / driver behavior.

## 🖱️ Supported Hardware

- **Primary tested device: Kensington SlimBlade Pro**, with 4 independent buttons, a trackball, and horizontal twist-to-scroll. All three presets are designed around it.
- **Universal by design:** TrackballPad does not depend on a specific model. It works with standard mouse button, movement and scroll events, so any macOS-compatible multi-button trackball or mouse (2, 3, 4, 5+ buttons) that sends these events can be adapted with the built-in **Key Binding & Settings** recorder: record each physical button, then choose its actions. Scroll rings or twist controls that only report horizontal scrolling are handled too.
- **Honest testing status:** real-hardware testing has only been done on the **Kensington SlimBlade Pro**, because it is the only model on hand. Other devices should work in principle but have not been verified.
- **Other trackballs and multi-button mice** (for example the Kensington Expert Mouse). Keep in mind:
  - Preset A's full four-finger layout expects **4 distinct buttons**;
  - twist-to-rotate (and twist-to-zoom in Presets B and C) expects a **scroll-wheel / twist-to-scroll** input. Devices with fewer buttons can use Preset B or a trimmed-down custom mapping.
- **Contributing:** if your trackball does not work out of the box, check its button numbers with the built-in **Button Number Inspector**, then please open an [Issue](https://github.com/r7780120-art/TrackballPad/issues) or submit a **Pull Request** to add presets or improve hardware compatibility. Contributions are welcome!

- **Vendor software:** if vendor software such as Kensington Konnect, KensingtonWorks, or Konductor remaps buttons 3 / 4 to macros, shortcuts, or "disabled", TrackballPad never receives standard mouse button events for them. Set those buttons back to **standard mouse buttons** (e.g. middle click / button 4) in the vendor software so TrackballPad can intercept them.

## 🎛️ Preset A (default: full four-finger trackpad layout)

Mirrors the Magic Trackpad: the button you hold maps to the number of fingers. TrackballPad was tuned against the Trackpad gestures documented by Apple here: [Trackpad gestures on Mac](https://support.apple.com/en-us/102482).

| Button | Fingers | Action | Result |
|---|---|---|---|
| **Button 1** | 1 finger | Short press / hold and drag | Left click / drag |
| **Button 2** | 2 fingers | Short press | Right click |
| | | Double tap | **Smart zoom** |
| | | Hold + roll left briefly / roll right | Back / Forward |
| | | Hold + roll left for longer (default 270 ms) then release | **Notification Center** |
| | | Hold + roll up-right / down-left | **Pinch zoom** (up-right = zoom in, down-left = zoom out) |
| | | Hold + twist | **Rotate** (continuous, follows the twist) |
| **Button 3** | 3 fingers | Short press | **Look Up / preview link** (⌃⌘D) |
| | | Hold + roll left / right | Switch Spaces |
| | | Hold + roll up-right | Show Desktop |
| | | Hold + roll down-left | Launchpad |
| | | Hold with the ball still until the ring fills (default 0.8 s) | **Drag mode** (approximates three-finger drag) |
| **Button 4** | 4 fingers | Short press | Unassigned (bind anything, e.g. middle click) |
| | | Hold + roll up | Mission Control |
| | | Hold + roll down | App Exposé |
| | | Hold + roll left / right | Switch Spaces / full-screen apps |

**Drag mode (Button 3):** hold Button 3 and keep the ball still. A ring beside the pointer fills up (default 0.8 s, adjustable with the **Three-Finger Drag Hold Time** slider). When it is full, drag mode starts: you can release Button 3, and rolling the ball now drags whatever is under the pointer, like holding the left mouse button. Press Button 3 again to drop and exit drag mode; that press does not trigger Look Up. If you release Button 3 before the ring fills, it is a normal short press (Look Up). If you roll the ball before the ring fills, the ring is cancelled and the usual Button 3 swipe runs. Pressing any button other than Button 3 while dragging drops and exits drag mode first, then runs that button's normal action.

> 💡 The double-tap window for Button 2 is 180 ms, so a single right click waits about 0.18 s to rule out a double tap. If that bothers you, move smart zoom to a short press of Button 4.

### Other presets

- **Preset B · Single-button minimal** (`B_single_button`): Button 2 short press = right click, hold and roll = three-finger gestures (up = Mission Control, down = App Exposé, left/right = Spaces), hold + twist = zoom. Button 3 short press = middle click, roll up/down = Show Desktop / Launchpad. Button 4 roll left/right = Back / Forward.
- **Preset C · Dual top-button layered** (`C_dual_top_layered`): Buttons 1 and 2 stay normal left/right click. Button 3 (usually top-left) short press = middle click, hold + roll = three-finger gestures. Button 4 (usually top-right) roll up/down = Show Desktop / Launchpad, left/right = Back / Forward, twist = zoom.

Switch presets anytime from the menu bar icon › **Presets**.

## 🚀 Quick Start

### Download a prebuilt app

Download the latest `TrackballPad-vX.Y.Z-macOS-arm64.zip` from [GitHub Releases](https://github.com/r7780120-art/TrackballPad/releases), unzip it and move `TrackballPad.app` to `/Applications`. The prebuilt app is for **Apple Silicon (arm64)** Macs and is ad-hoc signed (not notarized).

If macOS Gatekeeper warns that the app cannot be opened, run:

```bash
xattr -cr /Applications/TrackballPad.app
```

or allow it in **System Settings › Privacy & Security**. Then grant Accessibility permission as described below.

### Build from source

Requires macOS 12 or later and Xcode or the Xcode Command Line Tools (`xcode-select --install`):

```bash
git clone https://github.com/r7780120-art/TrackballPad.git
cd TrackballPad
./build.sh                                  # builds ./dist-app/TrackballPad.app
cp -R dist-app/TrackballPad.app /Applications/
open /Applications/TrackballPad.app
```

The build script generates the app icon from `Resources/AppIcon.png` and applies an ad-hoc signature.

### Permissions

1. On first launch macOS asks for permission. Enable **TrackballPad** in System Settings:
   - **macOS 26 and earlier**: System Settings › Privacy & Security › **Accessibility**
   - **macOS 27**: Accessibility has moved to **Privacy & Security › Device Control and Data Access**
2. Until permission is granted the app retries every 2 seconds; no restart is needed afterwards. The menu bar shows the current permission status.
3. Rebuilding changes the signature. If gestures suddenly stop working, toggle TrackballPad's permission **off and on again**.
4. Open **Key Binding & Settings…** from the menu bar, click **+ Record & Add** and press a physical button to add it, then choose its actions. If you prefer, open the **Button Number Inspector** and press each button to see its number (1 = left click, 2 = right click, 3 / 4 = the other buttons).
5. Press **⌃⌘=** (`Control + Command + =`) at any time to pause or resume gestures.

> 💡 **App Exposé does nothing?** macOS needs the matching trackpad gesture enabled:
> ```bash
> defaults write com.apple.dock showAppExposeGestureEnabled -bool true
> killall Dock
> ```

## ⚙️ Configuration

```
~/Library/Application Support/TrackballPad/config.json
```

Created on first launch. Save the file and it **reloads automatically**, or click **Reload Config** from the menu bar.

| Key | Default | Description |
|---|---|---|
| `activePreset` | `A_four_finger_full` | `A_four_finger_full` / `B_single_button` / `C_dual_top_layered`; shows `custom` after manual button edits |
| `gestureEngine` | `native_smooth` | `native_smooth` (native animated gestures) or `shortcut_trigger` (shortcut fallback, most compatible) |
| `doubleTapIntervalMs` | `180` | Maximum gap (ms) between two short presses to count as a double tap; only affects buttons with a `doubleTapAction` |
| `chordSimultaneousWindowMs` | `60` | Simultaneous press window (ms) for chord (combo button) detection (range 0–5000) |
| `rotationSensitivity` | `1.0` | Rotation sensitivity; a **negative** value reverses the rotation direction |
| `longLeftSwipeDurationMs` | `270` | Hold time (ms) of a left roll whose action is Back before releasing it opens Notification Center instead of going Back (range 200–1500) |
| `threeFingerDragHoldSeconds` | `0.8` | Seconds Button 3 must be held with the ball still for the ring to fill and enter drag mode (range 0.3–3.0) |
| `dragThresholdPx` | `18` | Pixels the ball must move while held before it counts as a gesture rather than a short press |
| `swipeSensitivity` | `1.0` | Swipe sensitivity |
| `zoomSensitivity` | `1.0` | Zoom sensitivity |
| `fullSwipeDistancePx` | `320` | Approximate roll distance (px) for a full Space switch |
| `scrollTriggerTicks` | `3` | Twist amount that triggers one zoom step in shortcut mode |
| `lockCursorDuringGesture` | `true` | Keep the pointer still during gestures |
| `naturalSwipeDirection` | `true` | Set to `false` if swipe directions are reversed |
| `excludedBundleIds` | `[]` | App bundle IDs where gesture interception pauses automatically |
| `appProfiles` | `[]` | Per-app button binding overrides keyed by bundle ID |
| `language` | `system` | Interface language: `system` (follow macOS), `zh` or `en` |

Most of these can be changed in the **Key Binding & Settings…** window without editing the file. Changes made in that window take effect only after you click **Save** at the bottom right; closing the window without saving discards them.

Per button: `shortPressAction`, `doubleTapAction`, `dragUp` / `dragDown` / `dragLeft` / `dragRight` / `dragUpLeft` / `dragUpRight` / `dragDownLeft` / `dragDownRight` (hold + roll), `holdScrollUp` / `holdScrollDown` (hold + twist), optional `chordButtons` (combo buttons) and `customShortcuts`.

Available actions: `none`, `passthrough`, `left_click`, `right_click`, `middle_click`, `spaces_left`, `spaces_right`, `mission_control`, `app_expose`, `show_desktop`, `launchpad`, `notification_center`, `back`, `forward`, `zoom_in`, `zoom_out`, `smart_zoom`, `rotate`, `look_up`, `custom_shortcut`.

## 🔧 How it works

- A `CGEventTap` intercepts button, movement and scroll events, with the state machine `idle → pressed → draggingGesture`.
- Buttons with gestures are intercepted on press; if the threshold isn't crossed, the original click is re-posted on release. Re-posted events carry an `eventSourceUserData` marker so they aren't intercepted again.
- Buttons without gestures (e.g. left click) pass through untouched, so normal clicking and dragging are unaffected.
- Native DockSwipe: on macOS 26 and earlier, private CGEvent fields are used (event types 29 + 30, fields 110 / 123 / 124 / 132, etc.). On macOS 27+, the Private HID Bridge builds events with an embedded IOHIDEvent via `IOHIDEventCreate` and `SLEventSetIOHIDEvent`.
- Zoom uses Magnify events (type 29, subtype 8); rotation uses Rotation events (subtype 5); smart zoom uses ZoomToggle events (subtype 22); back/forward use navigation swipe events (subtype 16); Look Up sends ⌃⌘D.
- Notification Center is opened by simulating a click on the date and time in the top-right menu bar.

## ⚠️ Technical Limitations

TrackballPad runs entirely in **user space**: it intercepts input with `CGEventTap` and synthesizes macOS `CGEvent`, private `IOHIDEvent`, and SkyLight gesture events to imitate a trackpad. It is **not** a kernel extension and **not** a DriverKit virtual Magic Trackpad driver. This has practical consequences:

- **Some contexts are out of reach:** it does not work on the Lock Screen, the Login Window, or administrator elevation prompts, and it may not intercept buttons while macOS **Secure Input** is active (e.g. while typing in a password field).
- **Permission required:** macOS Accessibility permission must be granted (on macOS 27, this is under **Privacy & Security › Device Control and Data Access**). Rebuilding re-signs the app ad hoc, so the permission has to be toggled **off and on again**.
- **Private APIs:** `native_smooth` relies on undocumented macOS HID / DockSwipe event fields, so a future major macOS update could break smooth gestures. The built-in `shortcut_trigger` fallback mode covers that case.
- **No real multi-touch hardware:** Force Touch and a multi-touch surface are not emulated. Look Up uses macOS's `Control + Command + D` shortcut, and two-finger double-tap Smart Zoom adds a configurable right-click disambiguation window on Button 2 (about 180 ms, set by `doubleTapIntervalMs`).

## 🙏 Acknowledgments

The private gesture event formats and the macOS 27 HID approach are inspired by the public implementation of [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix). Thanks to its author and community.

## ™️ Trademarks

TrackballPad is an independent project. It is not affiliated with, endorsed by, or sponsored by Apple Inc. or Kensington. Apple, macOS, Magic Trackpad, Mission Control, Launchpad, Kensington, SlimBlade Pro, Expert Mouse, KensingtonWorks, Kensington Konnect, and Konductor are trademarks of their respective owners, mentioned only to describe compatibility and the gestures this project imitates.

## 📄 License

[MIT License](LICENSE) © 2026 r7780120-art
