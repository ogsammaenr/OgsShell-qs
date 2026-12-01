---
title: "Game Mode Simple Bar Component"
type: ui-component
tags:
  - quickshell/qml
  - ui/gamemode-bar
  - performance/zero-animation
  - hyprland/gamemode
  - layershell/wayland
status: active
---

# Game Mode Simple Bar Component

> [!NOTE]
> `shell/components/bar/GameModeBar.qml` provides an ultra-lightweight, zero-animation, zero-shader flat top status bar that activates automatically when Hyprland Game Mode (`ipc.hyprState.config.game_mode === true`) is enabled via `[[Hyprland-Profile-Service]]`.

---

## 1. Purpose & Performance Architecture

When Game Mode is toggled on through `[[Control-Center-Widget]]` or `[[Settings-Application-Component]]`, the Go daemon disables Hyprland blur, shadows, rounding (`0px`), gaps, and compositor animations. `GameModeBar` mirrors this philosophy in the Quickshell frontend:

* **Zero Animation Loop Overhead:** Contains no `SpringAnimation`, `NumberAnimation`, `ColorAnimation`, or `Behavior` blocks—preventing unnecessary Qt scenegraph frame redraws during gaming sessions.
* **Zero GPU Shader / CurveRenderer Overhead:** Uses plain flat `Rectangle` surfaces and `Row` layouts with zero `QtQuick.Shapes`, `RectangularGlow`, or `FastBlur` effects.
* **Shared Single EGL Surface:** Hosted via `LazyLoader` directly inside `[[Shell-Root-PanelWindow|islandWindow]]` (`0 MB` RAM when Game Mode is off). When active, `[[Screen-Corners-Component]]` (including `bottomCornersWindow`), `[[Corner-Island-HUD-Component]]`, `[[Top-Right-Tray-HUD-Component]]`, and `[[Pinned-Metrics-Widget]]` are suppressed.
* **Fullscreen Game Isolation:** Respects per-monitor `hasFullscreenWindow` (`FSMODE_FULLSCREEN >= 2`), collapsing visibility and Wayland input masks to `0×0` while a fullscreen game is active.

---

## 2. Bar Layout Specification

```text
┌──────────────────────────────────────────────────────────────────────────────────────────────────────┐
│ (󰊗) ( ━━ · · · )  │ (󰎈 Parça · Sanatçı) │ ( 16:54 | 1 Ara Sal ) │ (CPU GPU RAM NET) │ (Wi-Fi|BT) (󰂚 2)│
│      LEFT         │    LEFT-OF-CENTER   │        CENTER         │  RIGHT-OF-CENTER  │      RIGHT     │
└──────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

1. **Left Section:**
   * **Game Mode Exit Icon Button:** Compact circular/pill gamepad-only icon button (`󰊗`) that calls `ipc.setHyprGameMode(false)` on left-click to immediately restore the normal `[[Dynamic-Island-Component]]` / Notch experience.
   * **Per-Monitor Workspace Pill & Dots Capsule:** Isolated to the current `hyprMonitor` / `screen` using `ogsShell`'s native pill-and-dots language (active workspace rendered as an accent horizontal pill, occupied workspaces as solid dots, empty workspaces as muted dots; click and mouse-wheel switching with zero animations).
2. **Left-of-Center Section (Active Media):**
   * Positioned immediately to the left of the centered clock/date capsule whenever an MPRIS player (`Quickshell.Services.Mpris`) has active media (`[[Media-Widget]]` playback detection, zero equalizer animations).
   * Displays static play/pause icon (`󰎈` / `󰏤`) + `Title · Artist` with automatic width clamping (`Text.ElideRight`) so it never collides with the left workspace pill.
   * Left-click toggles Play/Pause; right-click opens `[[Media-Player-View]]`.
3. **Center Section:**
   * **Clock & Date:** Reactive bindings to `[[Clock-Manager]]` (`currentDisplayTime` and `currentDisplayDate`), clickable to open the Clock or Calendar expanded modal.
   * **Recording Pill (Conditional):** Static red `REC mm:ss` badge when `ipc.isRecording` is active (left-click stops recording).
4. **Right-of-Center Section (Telemetry):**
   * Positioned immediately to the right of the centered clock/date cluster when horizontal space permits.
   * Live readings from `[[Daemon-IPC-Client]]`: **CPU** (`%` + `°C`), **GPU** (`%` + `°C`), **RAM** (`%`), and **Network** throughput (`↓/↑`).
5. **Right Section (Connectivity & Unread Notifications):**
   * **Network Status:** Ethernet or Wi-Fi icon + interface/SSID label (clickable to open the Wi-Fi view in `[[Control-Center-Widget]]`).
   * **Bluetooth Status:** Adapter power & connected device count indicator (clickable to open the Bluetooth view).
   * **Unread Notification Counter:** Displays `ipc.unreadNotificationCount` (`󰂚 N`, or `󰂛` when DND is active). While Game Mode notification suppression is enabled, incoming notifications skip transient HUD pop-ups and silently increment this badge; clicking opens the Notifications view.

---

## 3. Modal & Launcher Compatibility

Even while `GameModeBar` is active, high-priority `EXPANDED` overlays inside `[[Dynamic-Island-Component]]` remain fully usable (`[[App-Launcher-Widget]]`, `[[Control-Center-Widget]]`, `[[Clock-Suite-View]]`, `[[Calendar-Widget]]`, `[[Media-Player-View]]`, `[[Keyring-Prompt-Modal]]`). They appear directly below the bar in a flat, zero-animation, zero-shadow container matching Hyprland's `rounding = 0` game-mode aesthetic.

---

## 4. Configuration Keys (`config.json`)

Controlled via the `game_mode` object documented in `[[Configuration-System-Spec]]`:

* `game_mode.simple_bar` (`bool`, default `true`)
* `game_mode.bar_height` (`int`, default `36`)
* `game_mode.disable_screen_corners` (`bool`, default `true`)
* `game_mode.disable_shadows` (`bool`, default `true`)
* `game_mode.suppress_notifications` (`bool`, default `true`)
* `game_mode.show_metrics` (`bool`, default `true`)

---

## 5. Related Links

* Root Window & LayerShell: `[[Shell-Root-PanelWindow]]`
* Dynamic Island Component: `[[Dynamic-Island-Component]]`
* Hyprland Game Mode Service: `[[Hyprland-Profile-Service]]`
* Configuration Schema: `[[Configuration-System-Spec]]`
* IPC Telemetry Client: `[[Daemon-IPC-Client]]`
* Clock Engine: `[[Clock-Manager]]`
* Control Center: `[[Control-Center-Widget]]`
* App Launcher: `[[App-Launcher-Widget]]`
* Design Tokens: `[[Style-Design-Tokens]]`
