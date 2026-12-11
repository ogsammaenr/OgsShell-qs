---
title: "Color Picker Studio View & Surface Widgets"
type: ui-component
tags:
  - ui/color-picker
  - ui/control-center
  - ui/dynamic-island
  - quickshell/qml
  - apple-hig
status: active
---

# Color Picker Studio View & Surface Widgets

Embedded Apple HIG Studio Bento color manager hosted as a lazy-loaded sub-view inside `[[Control-Center-Widget]]` (`ColorPickerView.qml`), paired with a live Control Center tile (`color_picker`), a rich `[[Dynamic-Island-Component]]` `TRANSIENT` swatch card, `[[Bottom-Command-Notch]]` commands, and `[[Settings-Application-Component]]` `hyprpicker` configuration controls.

> [!NOTE]
> The `color_picker` tile is registered in `ControlCenterCatalog.js` as an optional widget so users can place it freely in Grid Studio without altering their existing layout. Left-clicking opens `ColorPickerView`; right-clicking collapses the island and launches `hyprpicker` immediately.

## File Locations

* **Studio Sub-App:** `shell/components/widgets/controlcenter/views/ColorPickerView.qml`
* **Router Registration:** `shell/components/widgets/controlcenter/ControlCenterView.qml` (`currentView === "COLOR_PICKER"`, preferred island size `500×360`)
* **Control Center Tile:** `shell/components/widgets/controlcenter/ControlCenterTile.qml` (`widgetId === "color_picker"`) & `shell/backend/ControlCenterCatalog.js`
* **Dynamic Island Transient Card:** `shell/components/island/DynamicIsland.qml` (`onColorPicked`) & `shell/components/island/NotificationCardView.qml` (`type === "color"`)
* **Bottom Command Notch:** `shell/components/bottomnotch/BottomCommandNotch.qml` (`:color`, `:pick`, `:colors`)
* **Settings App Section:** `settings_app/pages/SystemPage.qml` ("Renk Seçici (hyprpicker)" card bound to `Config.colorPicker*`)

## UI Architecture (`ColorPickerView.qml`)

1. **Header (`CCViewHeader`):**
   - Back button returning to `ControlCenterMain`.
   - Title ("Renk Seçici") + live format/count subtitle.
   - Trailing controls: compact active format pill selector (`HEX`, `RGB`, `HSL`, `OKLCH`) and prominent **"Renk Seç"** button (collapses Dynamic Island cleanly before triggering `ipc.pickColor()`).
2. **Selected Color Hero Bento Card:**
   - Large rounded live color swatch with favorite star toggle (`󰓎`/`󰓒`) and WCAG 2.1 contrast badges against dark (`#11111B`) and light (`#FFFFFF`) text (`AA`/`AAA`).
   - 2×2 one-click copyable format tiles (`HEX`, `RGB`, `HSL`, `OKLCH`) with active format highlight and subtle "Kopyalandı" feedback flash.
   - **7-Step Tints & Shades Strip:** Automatically generated lighter/darker luminance stops derived from the selected color; clicking any shade selects/copies it immediately.
3. **Tabbed History & Favorites Grid (`CCSegmentedControl`):**
   - **Geçmiş (History)** and **Favoriler (Favorites)** tabs with counts and a "Temizle" action for non-favorite history.
   - Responsive swatch grid cards: left-click selects & copies in the active format; right-click toggles favorite (or removes in favorites tab) with quick hover actions.

## Dynamic Island `TRANSIENT` Swatch Card

When `DaemonIPC.colorPicked` fires after a `hyprpicker` selection:
* Plays a subtle audio confirmation cue via `[[Audio-Feedback-Service]]`.
* Enqueues a 4-second rich `type: "color"` card onto the notification deck (bypassing DND because it is an explicit user-initiated action).
* Renders a high-contrast rounded swatch square (with subtle border for dark/light colors), the copied primary code, and the secondary format code.
* Left-clicking the card opens `ColorPickerView` inside `[[Dynamic-Island-Component]]`.

## CLI & Command Runner Triggers

* **CLI (`scripts/ogsshell.sh`):**
  * `ogsshell color [hex|rgb|hsl|oklch]` → Launches `hyprpicker` (optional one-shot format override).
  * `ogsshell colors` / `ogsshell color history` → Toggles `ColorPickerView` in Dynamic Island.
* **Bottom Command Notch:**
  * `:color` / `:pick` (`:color rgb`, `:color oklch`, ...) → Launches `hyprpicker`.
  * `:colors` / `:color history` → Opens `ColorPickerView`.

## Connected Services & Specs

* Go Backend Service: `[[Color-Picker-Service]]`
* IPC Client: `[[Daemon-IPC-Client]]`
* Control Center Suite: `[[Control-Center-Widget]]`
* Dynamic Island Component: `[[Dynamic-Island-Component]]`
* Notification Card View: `[[Notification-Card-View]]`
* Bottom Command Notch: `[[Bottom-Command-Notch]]`
* Settings App: `[[Settings-Application-Component]]`
* Configuration System: `[[Configuration-System-Spec]]`
* Design Tokens: `[[Style-Design-Tokens]]`
