---
title: "Calendar Widget & Hybrid Cockpit Switcher UI Component"
type: ui-component
tags:
  - ui/widget
  - calendar
  - hybrid-cockpit
  - events
  - holidays
  - quickshell/qml
status: active
---

# Calendar Widget & Hybrid Cockpit Switcher UI Component

> [!NOTE]
> `shell/components/widgets/calendar/CalendarWidget.qml` hosts the theme-reactive **Hybrid Cockpit Switcher** calendar application inside the expanded `568×372` state of `[[Dynamic-Island-Component]]`. Every surface, border, badge, category dot, holiday tag, and button binds reactively to `[[Style-Design-Tokens]]` (`Style.*`) with automatic luminance contrast ink via `CalendarHelper.contrastTextOn()`.

---

## 1. Architecture & Subcomponents (`shell/components/widgets/calendar/`)

| File | Role |
| :--- | :--- |
| `CalendarWidget.qml` | Root coordinator (`568×372`), merges disk + IPC events, manages keyboard navigation (`←↑↓→`, `PageUp/Dn`, `T`, `N`, `1/2/3`, `Esc`), and coordinates left/right Bento cards. |
| `MonthGridView.qml` | Permanent left Bento card (`284px`): interactive 6×7 month matrix, weekend tinting, theme-reactive category dots, national/religious/half-day Arefe indicators, wheel-scroll month navigation, contextual bottom strip, and inline `3×4` Month & Year Quick Jump Popover. |
| `DayDetailView.qml` | Dynamic right Bento card with a `SpringAnimation` (`spring: 28.0`, `damping: 0.78`) 3-way pill switcher (`Gün` · `Yaklaşan` · `Tatiller`), live selected-day agenda with quick-add bar, chronological upcoming feed, filterable Turkish holiday countdown list with `sync_holidays` sync, and inline editor host. |
| `EventEditorPane.qml` | Inline create/edit pane rendered inside the right card so the left month grid stays clickable for instant date picking. Supports `title`, `description`, `all_day` toggle, scroll/click tabular time steppers, 6 theme-reactive semantic color tokens (`accent`, `cyan`, `orange`, `yellow`, `magenta`, `red`), and backend-faithful reminder pills (`0`, `5`, `15`, `30`, `60` min). |
| `CalendarHelper.js` | Shared `.pragma library` module providing Turkish date formatting, ISO week numbers, single-source-of-truth Turkish National & Diyanet Religious Holiday tables (2024–2035), event merging/sorting, semantic color token resolution, and luminance contrast calculation. |

---

## 2. Theme Reactivity & Data Synchronization

* **Semantic Theme Color Tokens:** Newly created or edited events store theme-semantic tokens (`"accent"`, `"cyan"`, `"orange"`, `"yellow"`, `"magenta"`, `"red"`) in `event.color` (while remaining backward-compatible with legacy hex strings). Switching themes live via `[[Theme-Service]]` instantly recolors every card stripe, calendar dot, switcher pill, and contrast ink across all built-in and custom palettes.
* **Instant Full-Year Event Availability:** `[[Daemon-IPC-Client]]` watches `$XDG_CONFIG_HOME/ogsShell/calendar_events.json` via `FileView` (strict `ogsShell` XDG standard) and merges it with live `calendar_events_update` and `calendar_month_data` broadcasts from `[[Calendar-Service]]`, ensuring the `Yaklaşan` feed and leading/trailing month cells are populated from `t=0ms`.
* **Complete Backend CRUD Integration:** Exposes `addCalendarEvent` (with `description`, `all_day`, `color`), `updateCalendarEvent`, `toggleCalendarEvent`, `deleteCalendarEvent`, `requestHolidays`, and `syncHolidays` in `[[Daemon-IPC-Client]]`.

---

## 3. Keyboard & Pointer Interactions

> [!TIP]
> Single-clicking any day updates the right agenda immediately (or updates the event date while `EventEditorPane` is open). Double-clicking any day opens the inline new-event editor for that date.

* **Mouse Wheel (on Month Grid):** Debounced smooth navigation between previous/next months.
* **Keyboard Shortcuts (when no text field is focused):**
  - `←` `→` `↑` `↓`: Move selection by day/week (automatically switching months across boundaries).
  - `PageUp` / `PageDown`: Switch month (`Shift + PageUp/PageDown` switches year).
  - `T`: Jump back to today.
  - `N`: Open inline new-event editor for the selected date.
  - `1` / `2` / `3`: Switch right pane between `Gün`, `Yaklaşan`, and `Tatiller`.
  - `Esc`: Close inline editor or Month/Year picker.

---

## 4. Related Links

* Backend Service: `[[Calendar-Service]]`
* IPC Client: `[[Daemon-IPC-Client]]`
* IPC Schema: `[[IPC-Socket-Schema]]`
* Dynamic Island: `[[Dynamic-Island-Component]]`
* Clock Suite Reference: `[[Clock-Suite-View]]`
* Design Tokens: `[[Style-Design-Tokens]]`
* Minimal HIG Spec: `[[Apple-HIG-Minimal-Design-System]]`
