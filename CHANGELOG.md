# Changelog

All notable changes to TrackballPad are documented in this file.

## v1.2.0 (2026-12-23)

### Added
- **Diagonal roll gestures** (`dragUpLeft`, `dragUpRight`, `dragDownLeft`, `dragDownRight`) with ±22.5° diagonal sector detection (active only when bound). Continuous smooth pinch zoom along the 45° diagonal vector when bound to Zoom In / Zoom Out in `native_smooth` mode.
- **Chord (combo button) support (Beta)** with configurable `chordSimultaneousWindowMs` (default `60 ms`).
- **Per-app profiles** (`appProfiles`) and **excluded apps** (`excludedBundleIds`) management in the settings window.
- **Custom keyboard shortcut actions** (`custom_shortcut`) with inline shortcut recording.
- **Export / Import** JSON configuration backup buttons in the footer bar.
- **Version number display** in the settings window title and menu bar **Check for Updates…** item.
- **Streamlined auto-update UI** (`UpdateManager`): auto-selects the fastest source (GitCode / GitHub) with a live progress window, skips extra confirmation dialogs, and shows an "Up to date" alert when already on the latest version.

### Changed
- **Preset A default layout updated**: Button 2 pinch zoom moved to **Hold + Roll Up-Right / Down-Left**; Button 3 Show Desktop / Launchpad moved to **Hold + Roll Up-Right / Down-Left**; Button 4 Mission Control / App Exposé moved to **Hold + Roll Up / Down**.
- **Bottom Save bar**: replaced the top-right Save flow with a dedicated bottom bar (**Revert** / **Save** / **Export…** / **Import…**) with close-with-unsaved confirmation.
- **Accessibility permission UX**: moved **Accessibility** to the top of the menu bar above **Pause Gestures**. Settings are read-only and grayed out until permission is granted, with a concise top warning banner. **Export…** remains enabled with a backup tip (`Tip: Export settings before updating.`).
- Removed the redundant manual-button-number note from the capture permission alert.

### Fixed
- Strict down/up pairing for intercepted buttons (`activeButtons`, `heldButtons`, `swallowedDownButtons`) to prevent stuck clicks.
- Cancel drag-mode countdown cleanly when transitioning into a chord.

## v1.1.0

- Added three-finger drag mode (Button 3 hold ring with configurable `threeFingerDragHoldSeconds`).
- Added long left-roll Notification Center trigger with configurable `longLeftSwipeDurationMs`.
- Added Settings Save workflow and trademark/non-affiliation notice.

## v1.0.0

- Initial release with native smooth trackpad gestures, shortcut fallback, Preset A/B/C, key binding settings window, bilingual UI (English / Chinese), and global pause shortcut (`⌃⌘=`).
