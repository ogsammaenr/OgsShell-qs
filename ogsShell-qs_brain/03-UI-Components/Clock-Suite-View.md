---
title: "Clock Suite View Component"
type: ui-component
tags:
  - ui/widget
  - widget/clock
  - bento-cockpit
  - world-clock
  - pomodoro
  - stopwatch
  - alarms
  - quickshell/qml
status: active
---

# Clock Suite View Component (Bento Cockpit)

> [!NOTE]
> `shell/components/widgets/clock/ClockSuiteView.qml` coordinates the theme-reactive **Bento Cockpit** Clock App Suite inside the expanded `520×356` state of `[[Dynamic-Island-Component]]`. All surfaces, borders, rings, badges, and ink colors bind reactively to `[[Style-Design-Tokens]]` (`Style.*`) with automatic luminance contrast via `ClockManager.contrastTextOn()`.

---

## 1. Navigation & Theme Reactivity (`ClockSuiteView.qml`)

* **Theme-Tinted Sliding Segmented Bar:** 4-tab pill track (`Saat`, `Pomodoro`, `Kronometre`, `Alarmlar`) with `SpringAnimation` (`spring: 28.0`, `damping: 0.78`, `epsilon: 0.01`) whose selection capsule dynamically follows the active theme's `Style.accent` (and `Style.accentSecondary` in Pomodoro break phase).
* **Live Activity Pulse Dots:** Animated indicator dots appear automatically beside `Pomodoro` and `Kronometre` while their respective background timers are running in `[[Clock-Manager]]`.
* **Tabular Figures (`tnum`):** Every digital readout across all four tabs uses `Style.fontDisplay` with `font.features: ({ "tnum": 1 })` to prevent horizontal digit jitter.

---

## 2. Sub-Tabs & Bento Modules

1. **Saat — Bento Zaman Dashboard'u (`WorldClockTab.qml`):**
   - **Row 1 Left (Hero Clock Tile):** Active city/UTC pill, settings gear button, giant tabular `hh:mm:ss` readout, full localized date, and a live `00:00 → 24:00` day progress bar (`ClockManager.currentDayProgress`).
   - **Row 1 Right (Dünya Saatleri Tile):** 3 live secondary cities (`ClockManager.secondaryWorldClocks`) with day/night indicator dots (`Style.accent` / `Style.accentSecondary`), relative offset (`-3 sa · Bugün`, `+6 sa · Yarın`), and click-to-promote primary timezone switching.
   - **Row 2 Left (Sıradaki Alarm Tile):** Live countdown to the next enabled alarm from `[[Alarm-Service]]` with one-tap `Style.accent` disable toggle and click-through navigation to `ALARMS`.
   - **Row 2 Right (Hızlı Odak · Pomodoro Tile):** `Style.accentSecondary`-tinted Bento launcher showing live Pomodoro countdown, session progress (`X/Y`), circular play/pause trigger, and click-through navigation to `POMODORO`.
   - **Settings Bento Sheet:** 3×2 city preset grid (İstanbul, Londra, New York, Tokyo, Berlin, Dubai) + 12h/24h and seconds toggles.
2. **Pomodoro (`PomodoroTab.qml`):**
   - **Hero Bento Card:** Left smooth `Canvas` circular progress ring (theme-reactive `Style.accent` for work / `Style.accentSecondary` for break, auto-repaints on progress and theme switches) with centered percentage; right clickable `ODAKLANMA` / `MOLA` phase capsules, large tabular countdown, and next-phase subtitle.
   - **Middle Split Bento Row:** Left quick presets (`25 / 5`, `50 / 10`, `15 / 3`) + custom stepper settings view; right `Günlük Hedef` session counter and horizontal capsule progress stack.
   - **Bottom Action Dock:** `Sıfırla` frosted glass button + contrast-aware primary `Başlat` / `Duraklat` / `Devam Et` button.
3. **Kronometre (`StopwatchTab.qml`):**
   - **Top Counter Bento:** Centered tabular `MM:SS` + theme-green `.hh` readout with active/paused/ready status badge.
   - **Middle Split Bento Row:** Left live statistics card (`EN HIZLI`, `ORTALAMA`, `EN YAVAŞ` from `ClockManager.stopwatchStats`); right scrollable `TUR GEÇMİŞİ` list highlighting fastest (`Style.accentGreen`) and slowest (`Style.accentRed`) laps.
   - **Bottom Action Dock:** `Tur Al` / `Sıfırla` and `Başlat` / `Durdur` / `Devam Et` controls.
4. **Alarmlar (`AlarmsTab.qml`):**
   - **2×2 Tactile Bento Grid:** Scrollable 2-column grid of rounded Bento alarm cards (active alarms use soft `Style.accent` glass fill + iOS toggle switch, label, repeat summary, live countdown, hover delete) followed by a dedicated `+ Yeni Alarm` grid card.
   - **Bottom Summary Dock:** Displays active alarm count, next alarm countdown, and a permanent `+ Yeni` button.
   - **Add Alarm Bento Sheet:** Integrates `[[Time-Picker-Component]]`, label input, repeat presets (`Hafta İçi`, `Her Gün`, `Tek Sefer`), and 7 themed day pills over `[[Daemon-IPC-Client]]`.

---

## 3. Related Links

* State Coordinator: `[[Clock-Manager]]`
* Clock Widget: `[[Clock-Widget]]`
* Time Picker: `[[Time-Picker-Component]]`
* Dynamic Island: `[[Dynamic-Island-Component]]`
* Alarm Service: `[[Alarm-Service]]`
* Design Tokens: `[[Style-Design-Tokens]]`
* Control Center Bento Reference: `[[Control-Center-Widget]]`
