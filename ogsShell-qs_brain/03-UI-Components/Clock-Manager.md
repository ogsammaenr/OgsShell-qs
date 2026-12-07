---
title: "Clock Manager Singleton & Live Activities Engine"
type: ui-component
tags:
  - ui/singleton
  - live-activities
  - pomodoro
  - stopwatch
  - bento-cockpit
  - quickshell/qml
status: active
---

# Clock Manager Singleton & Live Activities Engine

> [!NOTE]
> `shell/components/widgets/clock/ClockManager.qml` is a QML singleton managing background timer state (Stopwatch & Pomodoro), live world clock calculations, lap analytics, alarm countdown helpers, theme contrast utilities, and real-time **Live Activities** telemetry for `[[Dynamic-Island-Component]]`.

---

## 1. Features & State Machine

* **Stopwatch Engine & Analytics:** Accumulates elapsed milliseconds at ~30 FPS, tracks lap deltas, and exposes reactive `stopwatchStats` (`count`, `fastestMs`, `slowestMs`, `avgMs`, `fastestLap`, `slowestLap`) for `[[Clock-Suite-View]]`.
* **Pomodoro Engine:** Dual-phase interval timer (**Çalışma** & **Mola**) with configurable durations (`pomodoroWorkMinutes`, `pomodoroBreakMinutes`), one-tap preset helper (`applyPomodoroPreset(workMins, breakMins)`), target session tracking, completion signals, and goal notifications.
* **Global Time, Day Progress & World Clocks:** Centralizes active timezone (`selectedUtcOffsetHours`), city/country, 12h/24h format, `currentDayProgress` (`0.0 → 1.0`), `worldCitiesCatalog` (6 cities), and `secondaryWorldClocks` (3 live secondary cities with day/night flag and relative day/hour diff).
* **Alarm Countdown & Theme Contrast Helpers:** Provides `minutesUntilAlarm`, `formatCountdownMinutes`, `findNextActiveAlarm`, `formatDaysSummary`, and `contrastTextOn(color)` (relative luminance ink calculation so Bento buttons/toggles remain legible across all `[[Style-Design-Tokens]]` palettes).
* **Live Activities Engine:**
  - Evaluates `activeLiveActivity`: `"stopwatch"` | `"pomodoro"` | `"none"`.
  - Formats real-time badge strings (`liveActivityTitle`, `liveActivitySubtitle`, `liveActivityColor`).
  - Sets `liveActivityTargetTab` for deep-linking click events.

---

## 2. Related Links

* Clock Suite: `[[Clock-Suite-View]]`
* Clock Widget: `[[Clock-Widget]]`
* Dynamic Island: `[[Dynamic-Island-Component]]`
* Alarm Service: `[[Alarm-Service]]`
* Design Tokens: `[[Style-Design-Tokens]]`
