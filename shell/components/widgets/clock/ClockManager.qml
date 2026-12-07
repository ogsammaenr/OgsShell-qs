pragma Singleton

import QtQuick
import Quickshell
import "../../.."

QtObject {
  id: root

  // =========================================================================
  // 1. STOPWATCH ENGINE
  // =========================================================================
  property bool stopwatchRunning: false
  property double stopwatchStartTime: 0
  property int stopwatchAccumulatedMs: 0
  property int stopwatchElapsedMs: 0
  property var stopwatchLaps: []

  readonly property string stopwatchFormattedTime: formatMs(stopwatchElapsedMs, true)

  function startStopwatch() {
    if (stopwatchRunning) return
    stopwatchStartTime = Date.now()
    stopwatchRunning = true
  }

  function pauseStopwatch() {
    if (!stopwatchRunning) return
    stopwatchAccumulatedMs += (Date.now() - stopwatchStartTime)
    stopwatchElapsedMs = stopwatchAccumulatedMs
    stopwatchRunning = false
  }

  function toggleStopwatch() {
    if (stopwatchRunning) pauseStopwatch()
    else startStopwatch()
  }

  function resetStopwatch() {
    stopwatchRunning = false
    stopwatchStartTime = 0
    stopwatchAccumulatedMs = 0
    stopwatchElapsedMs = 0
    stopwatchLaps = []
  }

  function lapStopwatch() {
    let currentTotal = stopwatchElapsedMs
    let prevTotal = 0
    if (stopwatchLaps.length > 0) {
      prevTotal = stopwatchLaps[0].totalMs
    }
    let delta = currentTotal - prevTotal

    let newLap = {
      "lapNumber": stopwatchLaps.length + 1,
      "lapMs": delta,
      "totalMs": currentTotal,
      "lapFormatted": formatMs(delta, true),
      "totalFormatted": formatMs(currentTotal, true)
    }

    let updated = [newLap].concat(stopwatchLaps)
    stopwatchLaps = updated
  }

  // =========================================================================
  // 2. POMODORO ENGINE (Dual-Phase: Çalışma & Mola + Target Stack)
  // =========================================================================
  property bool pomodoroRunning: false
  property string pomodoroPhase: "work" // "work" | "break"

  // Configurable Durations & Goal
  property int pomodoroWorkMinutes: 25
  property int pomodoroBreakMinutes: 5
  property int pomodoroTargetSessions: 4
  property int pomodoroCompletedSessions: 0

  property int pomodoroRemainingSec: 25 * 60
  property int pomodoroTotalSec: 25 * 60

  readonly property string pomodoroFormattedTime: {
    let m = Math.floor(pomodoroRemainingSec / 60)
    let s = pomodoroRemainingSec % 60
    return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s)
  }

  readonly property real pomodoroProgress: pomodoroTotalSec > 0 ? (1.0 - (pomodoroRemainingSec / pomodoroTotalSec)) : 0.0

  signal pomodoroCompleted(string phaseName)

  function startPomodoro() {
    pomodoroRunning = true
  }

  function pausePomodoro() {
    pomodoroRunning = false
  }

  function togglePomodoro() {
    if (pomodoroRunning) pausePomodoro()
    else startPomodoro()
  }

  function stopPomodoro() {
    pomodoroRunning = false
    setPomodoroPhase(pomodoroPhase)
  }

  function resetPomodoro() {
    pomodoroRunning = false
    pomodoroCompletedSessions = 0
    setPomodoroPhase("work")
  }

  function setWorkMinutes(mins) {
    let clamped = Math.max(1, Math.min(120, mins))
    pomodoroWorkMinutes = clamped
    if (pomodoroPhase === "work" && !pomodoroRunning) {
      pomodoroTotalSec = clamped * 60
      pomodoroRemainingSec = clamped * 60
    }
  }

  function setBreakMinutes(mins) {
    let clamped = Math.max(1, Math.min(60, mins))
    pomodoroBreakMinutes = clamped
    if (pomodoroPhase === "break" && !pomodoroRunning) {
      pomodoroTotalSec = clamped * 60
      pomodoroRemainingSec = clamped * 60
    }
  }

  function setTargetSessions(count) {
    let clamped = Math.max(1, Math.min(16, count))
    pomodoroTargetSessions = clamped
  }

  function setPomodoroPhase(phase) {
    pomodoroPhase = phase
    pomodoroRunning = false
    if (phase === "work") {
      pomodoroTotalSec = pomodoroWorkMinutes * 60
      pomodoroRemainingSec = pomodoroWorkMinutes * 60
    } else {
      pomodoroTotalSec = pomodoroBreakMinutes * 60
      pomodoroRemainingSec = pomodoroBreakMinutes * 60
    }
  }

  function tickPomodoro() {
    if (!pomodoroRunning) return
    if (pomodoroRemainingSec > 0) {
      pomodoroRemainingSec--
      if (pomodoroRemainingSec === 0) {
        if (pomodoroPhase === "work") {
          pomodoroCompletedSessions++
          let wasTargetReached = pomodoroCompletedSessions >= pomodoroTargetSessions
          setPomodoroPhase("break")
          pomodoroRunning = true // Immediately transition and run break countdown

          if (wasTargetReached) {
            root.pomodoroCompleted("target_reached")
          } else {
            root.pomodoroCompleted("work")
          }
        } else {
          setPomodoroPhase("work")
          pomodoroRunning = true // Immediately transition and run next work session countdown
          root.pomodoroCompleted("break")
        }
      }
    }
  }

  // =========================================================================
  // 3. LIVE ACTIVITIES DECISION ENGINE
  // =========================================================================
  readonly property string activeLiveActivity: {
    if (stopwatchRunning || stopwatchElapsedMs > 0) {
      return "stopwatch"
    }
    if (pomodoroRunning || (pomodoroRemainingSec < pomodoroTotalSec && pomodoroRemainingSec > 0)) {
      return "pomodoro"
    }
    return "none"
  }

  readonly property color liveActivityColor: {
    if (activeLiveActivity === "stopwatch") return Style.accentGreen
    if (activeLiveActivity === "pomodoro") return Style.accentOrange
    return Style.accentCyan
  }

  readonly property string liveActivityTitle: {
    if (activeLiveActivity === "stopwatch") return formatMs(stopwatchElapsedMs, false)
    if (activeLiveActivity === "pomodoro") return pomodoroFormattedTime
    return ""
  }

  readonly property string liveActivitySubtitle: {
    if (activeLiveActivity === "stopwatch") return stopwatchRunning ? "Kronometre" : "Kronometre (Duraklatıldı)"
    if (activeLiveActivity === "pomodoro") {
      let phaseStr = pomodoroPhase === "work" ? "Çalışma" : "Mola"
      let countStr = " · " + pomodoroCompletedSessions + "/" + pomodoroTargetSessions
      return (pomodoroRunning ? phaseStr : (phaseStr + " Duraklatıldı")) + countStr
    }
    return ""
  }

  readonly property string liveActivityTargetTab: {
    if (activeLiveActivity === "stopwatch") return "STOPWATCH"
    if (activeLiveActivity === "pomodoro") return "POMODORO"
    return "WORLD"
  }

  // =========================================================================
  // 4. GLOBAL TIME & LOCATION ENGINE
  // =========================================================================
  property string selectedCity: "İstanbul"
  property string selectedCountry: "Türkiye"
  property int selectedUtcOffsetHours: 3 // Default TRT (UTC+3)
  property bool is24HourFormat: true
  property bool showSeconds: true
  property var currentDateTime: new Date()

  // 1-second master clock ticker
  property var masterClockTimer: Timer {
    interval: 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.currentDateTime = new Date()
    }
  }

  // Reactive formatted time in chosen timezone and format
  readonly property string currentDisplayTime: {
    let utc = root.currentDateTime.getTime() + (root.currentDateTime.getTimezoneOffset() * 60000)
    let cityDate = new Date(utc + (3600000 * root.selectedUtcOffsetHours))
    let hh = cityDate.getHours()
    let mm = cityDate.getMinutes()

    let ampm = ""
    if (!root.is24HourFormat) {
      ampm = hh >= 12 ? " PM" : " AM"
      hh = hh % 12
      if (hh === 0) hh = 12
    }

    let hStr = hh < 10 ? "0" + hh : "" + hh
    let mStr = mm < 10 ? "0" + mm : "" + mm
    return hStr + ":" + mStr + ampm
  }

  readonly property string currentDisplaySeconds: {
    let utc = root.currentDateTime.getTime() + (root.currentDateTime.getTimezoneOffset() * 60000)
    let cityDate = new Date(utc + (3600000 * root.selectedUtcOffsetHours))
    let ss = cityDate.getSeconds()
    return ss < 10 ? "0" + ss : "" + ss
  }

  readonly property string currentDisplayDate: {
    let utc = root.currentDateTime.getTime() + (root.currentDateTime.getTimezoneOffset() * 60000)
    let cityDate = new Date(utc + (3600000 * root.selectedUtcOffsetHours))
    return Qt.formatDateTime(cityDate, "d MMM ddd")
  }

  readonly property string currentFullDate: {
    let utc = root.currentDateTime.getTime() + (root.currentDateTime.getTimezoneOffset() * 60000)
    let cityDate = new Date(utc + (3600000 * root.selectedUtcOffsetHours))
    return Qt.formatDateTime(cityDate, "dddd, d MMMM yyyy")
  }

  readonly property string currentUtcOffsetStr: "UTC" + (root.selectedUtcOffsetHours >= 0 ? "+" + root.selectedUtcOffsetHours : "" + root.selectedUtcOffsetHours)

  // Day progress (0.0 -> 1.0) in active timezone for Bento hero progress bar
  readonly property real currentDayProgress: {
    let utc = root.currentDateTime.getTime() + (root.currentDateTime.getTimezoneOffset() * 60000)
    let cityDate = new Date(utc + (3600000 * root.selectedUtcOffsetHours))
    let secOfDay = cityDate.getHours() * 3600 + cityDate.getMinutes() * 60 + cityDate.getSeconds()
    return Math.max(0.0, Math.min(1.0, secOfDay / 86400.0))
  }

  // Curated World Cities catalog for live Bento world clock strip & settings
  readonly property var worldCitiesCatalog: [
    { "city": "İstanbul", "country": "Türkiye", "offset": 3 },
    { "city": "Londra", "country": "İngiltere", "offset": 0 },
    { "city": "New York", "country": "ABD", "offset": -5 },
    { "city": "Tokyo", "country": "Japonya", "offset": 9 },
    { "city": "Berlin", "country": "Almanya", "offset": 1 },
    { "city": "Dubai", "country": "BAE", "offset": 4 }
  ]

  // 3 live secondary cities (always excludes currently selected primary city)
  readonly property var secondaryWorldClocks: {
    let _tick = root.currentDateTime
    let utcMs = _tick.getTime() + (_tick.getTimezoneOffset() * 60000)
    let primaryDate = new Date(utcMs + (3600000 * root.selectedUtcOffsetHours))
    let primaryDayKey = primaryDate.getFullYear() * 10000 + (primaryDate.getMonth() + 1) * 100 + primaryDate.getDate()

    let out = []
    for (let i = 0; i < worldCitiesCatalog.length && out.length < 3; i++) {
      let item = worldCitiesCatalog[i]
      if (item.city === root.selectedCity) continue

      let cDate = new Date(utcMs + (3600000 * item.offset))
      let hh = cDate.getHours()
      let mm = cDate.getMinutes()
      let isDay = hh >= 6 && hh < 19

      let displayH = hh
      let ampm = ""
      if (!root.is24HourFormat) {
        ampm = displayH >= 12 ? " PM" : " AM"
        displayH = displayH % 12
        if (displayH === 0) displayH = 12
      }
      let timeStr = (displayH < 10 ? "0" + displayH : "" + displayH) + ":" + (mm < 10 ? "0" + mm : "" + mm) + ampm

      let diffH = item.offset - root.selectedUtcOffsetHours
      let diffStr = diffH === 0 ? "Aynı saat" : ((diffH > 0 ? "+" : "") + diffH + " sa")

      let cityDayKey = cDate.getFullYear() * 10000 + (cDate.getMonth() + 1) * 100 + cDate.getDate()
      let dayRel = "Bugün"
      if (cityDayKey > primaryDayKey) dayRel = "Yarın"
      else if (cityDayKey < primaryDayKey) dayRel = "Dün"

      out.push({
        "city": item.city,
        "country": item.country,
        "offset": item.offset,
        "timeStr": timeStr,
        "metaStr": diffStr + " · " + dayRel,
        "isDay": isDay
      })
    }
    return out
  }

  // Computed Stopwatch Lap Statistics (Fastest, Average, Slowest)
  readonly property var stopwatchStats: {
    let laps = root.stopwatchLaps
    if (!laps || laps.length === 0) {
      return { "count": 0, "fastestMs": -1, "slowestMs": -1, "avgMs": -1, "fastestLap": -1, "slowestLap": -1 }
    }
    let minMs = laps[0].lapMs
    let maxMs = laps[0].lapMs
    let minLap = laps[0].lapNumber
    let maxLap = laps[0].lapNumber
    let sum = 0
    for (let i = 0; i < laps.length; i++) {
      let ms = laps[i].lapMs
      sum += ms
      if (ms < minMs) { minMs = ms; minLap = laps[i].lapNumber }
      if (ms > maxMs) { maxMs = ms; maxLap = laps[i].lapNumber }
    }
    return {
      "count": laps.length,
      "fastestMs": minMs,
      "slowestMs": maxMs,
      "avgMs": Math.round(sum / laps.length),
      "fastestLap": laps.length >= 2 ? minLap : -1,
      "slowestLap": laps.length >= 2 ? maxLap : -1
    }
  }

  // Theme contrast helper: returns crisp dark/light ink for any theme accent color
  function contrastTextOn(c) {
    if (!c) return "#000000"
    let lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
    return lum > 0.52 ? "#000000" : "#ffffff"
  }

  // Computes minutes until a given alarm (respecting weekday schedule)
  function minutesUntilAlarm(alarm, nowDate) {
    if (!alarm || !alarm.time) return -1
    let parts = ("" + alarm.time).split(":")
    if (parts.length < 2) return -1
    let targetH = parseInt(parts[0], 10)
    let targetM = parseInt(parts[1], 10)
    if (isNaN(targetH) || isNaN(targetM)) return -1

    let now = nowDate || root.currentDateTime
    let days = alarm.days || []

    for (let addDay = 0; addDay <= 7; addDay++) {
      let cand = new Date(now.getTime() + addDay * 86400000)
      cand.setHours(targetH, targetM, 0, 0)
      if (cand.getTime() <= now.getTime()) continue
      // JS getDay(): 0=Sun..6=Sat -> Alarm days: 1=Mon..7=Sun
      let isoDay = cand.getDay() === 0 ? 7 : cand.getDay()
      if (days.length === 0 || days.indexOf(isoDay) !== -1) {
        return Math.max(1, Math.round((cand.getTime() - now.getTime()) / 60000))
      }
    }
    return -1
  }

  function formatCountdownMinutes(totalMins) {
    if (totalMins < 0) return ""
    let d = Math.floor(totalMins / 1440)
    let rem = totalMins % 1440
    let h = Math.floor(rem / 60)
    let m = rem % 60
    if (d > 0) return d + " gün " + h + " sa sonra"
    if (h > 0 && m > 0) return h + " sa " + m + " dk sonra"
    if (h > 0) return h + " sa sonra"
    return m + " dk sonra"
  }

  function findNextActiveAlarm(alarmsList, nowDate) {
    if (!alarmsList || alarmsList.length === 0) return null
    let best = null
    let bestMins = 999999
    let activeCount = 0
    for (let i = 0; i < alarmsList.length; i++) {
      let a = alarmsList[i]
      if (!a || !a.enabled) continue
      activeCount++
      let mins = minutesUntilAlarm(a, nowDate)
      if (mins >= 0 && mins < bestMins) {
        bestMins = mins
        best = a
      }
    }
    if (!best) return { "alarm": null, "minutes": -1, "countdown": "", "activeCount": activeCount }
    return {
      "alarm": best,
      "minutes": bestMins,
      "countdown": formatCountdownMinutes(bestMins),
      "activeCount": activeCount
    }
  }

  function formatDaysSummary(days) {
    if (!days || days.length === 0) return "Tek Sefer"
    if (days.length === 7) return "Her Gün"
    if (days.length === 5 && days[0] === 1 && days[4] === 5) return "Hafta İçi"
    if (days.length === 2 && days[0] === 6 && days[1] === 7) return "Hafta Sonu"
    let dayNames = ["", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]
    return days.map(d => dayNames[d] || "").join(", ")
  }

  function applyPomodoroPreset(workMins, breakMins) {
    pomodoroRunning = false
    pomodoroWorkMinutes = workMins
    pomodoroBreakMinutes = breakMins
    setPomodoroPhase("work")
  }

  function setLocation(city, country, utcOffsetHours) {
    selectedCity = city
    selectedCountry = country
    selectedUtcOffsetHours = utcOffsetHours
  }

  // =========================================================================
  // Timers
  // =========================================================================
  // High-frequency Stopwatch Timer (approx 30fps update)
  property var stopwatchTimer: Timer {
    interval: 33
    running: root.stopwatchRunning
    repeat: true
    onTriggered: {
      if (root.stopwatchRunning) {
        root.stopwatchElapsedMs = root.stopwatchAccumulatedMs + (Date.now() - root.stopwatchStartTime)
      }
    }
  }

  // 1-second Pomodoro Timer
  property var pomodoroTimer: Timer {
    interval: 1000
    running: root.pomodoroRunning
    repeat: true
    onTriggered: {
      root.tickPomodoro()
    }
  }

  // Utility Time Formatter
  function formatMs(ms, includeHundredths) {
    let totalSec = Math.floor(ms / 1000)
    let m = Math.floor(totalSec / 60)
    let s = totalSec % 60
    let mStr = m < 10 ? "0" + m : m
    let sStr = s < 10 ? "0" + s : s

    if (includeHundredths) {
      let hundredths = Math.floor((ms % 1000) / 10)
      let hStr = hundredths < 10 ? "0" + hundredths : hundredths
      return mStr + ":" + sStr + "." + hStr
    } else {
      let tenths = Math.floor((ms % 1000) / 100)
      return mStr + ":" + sStr + "." + tenths
    }
  }
}
