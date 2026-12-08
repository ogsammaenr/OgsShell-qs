import QtQuick
import QtQuick.Layouts
import "../../.."
import "CalendarHelper.js" as Cal

Item {
  id: root

  required property var ipc

  // Hybrid Cockpit Switcher expanded footprint inside Dynamic Island
  readonly property int preferredIslandWidth: 568
  readonly property int preferredIslandHeight: 372

  property string todayStr: Cal.todayString()
  property int viewYear: new Date().getFullYear()
  property int viewMonth: new Date().getMonth() + 1 // 1-12
  property string selectedDateStr: todayStr
  property string rightMode: "DAY" // "DAY" | "UPCOMING" | "HOLIDAYS"
  property bool editorOpen: false
  property var editingEvent: null

  focus: true

  // Keep todayStr fresh across midnight when open
  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.todayStr = Cal.todayString()
  }

  // Unified merged events across calendar_events.json / calendar_events_update + currentMonthData
  readonly property var allEvents: {
    let allEv = (root.ipc && root.ipc.calendarEvents) ? root.ipc.calendarEvents : []
    let monthEv = (root.ipc && root.ipc.currentMonthData && root.ipc.currentMonthData.events) ? root.ipc.currentMonthData.events : []
    return Cal.mergeEvents(allEv, monthEv)
  }

  function requestMonth(year, month) {
    root.viewYear = year
    root.viewMonth = month
    if (root.ipc) {
      root.ipc.requestCalendarMonth(year, month)
    }
  }

  function navigateToDate(dateStr, switchToDayMode) {
    if (!dateStr || dateStr.length < 10) return
    root.selectedDateStr = dateStr
    let d = Cal.parseDate(dateStr)
    let y = d.getFullYear()
    let m = d.getMonth() + 1
    if (y !== root.viewYear || m !== root.viewMonth) {
      requestMonth(y, m)
    }
    if (switchToDayMode && !root.editorOpen) {
      root.rightMode = "DAY"
    }
  }

  function prevMonth() {
    if (root.viewMonth === 1) requestMonth(root.viewYear - 1, 12)
    else requestMonth(root.viewYear, root.viewMonth - 1)
  }

  function nextMonth() {
    if (root.viewMonth === 12) requestMonth(root.viewYear + 1, 1)
    else requestMonth(root.viewYear, root.viewMonth + 1)
  }

  function jumpToToday() {
    root.todayStr = Cal.todayString()
    navigateToDate(root.todayStr, !root.editorOpen)
  }

  function openNewEvent(dateStr) {
    let target = dateStr || root.selectedDateStr
    root.selectedDateStr = target
    root.editingEvent = null
    root.editorOpen = true
    rightPane.openEditorForEvent(null, target)
  }

  function openEditEvent(evt) {
    if (!evt) return
    let target = evt.date || root.selectedDateStr
    root.selectedDateStr = target
    root.editingEvent = evt
    root.editorOpen = true
    rightPane.openEditorForEvent(evt, target)
  }

  function closeEditor() {
    root.editorOpen = false
    root.editingEvent = null
    root.forceActiveFocus()
  }

  Component.onCompleted: {
    if (root.ipc) {
      root.ipc.requestCalendarMonth(root.viewYear, root.viewMonth)
      root.ipc.requestHolidays(root.viewYear)
    }
    root.forceActiveFocus()
  }

  // ===========================================================================
  // Keyboard Navigation (inactive while typing in inputs)
  // ===========================================================================
  Keys.onPressed: event => {
    if (event.key === Qt.Key_Escape) {
      if (root.editorOpen) {
        root.closeEditor()
        event.accepted = true
        return
      }
      if (monthGrid.showMonthPicker) {
        monthGrid.showMonthPicker = false
        event.accepted = true
        return
      }
      return
    }

    if (rightPane.textInputFocused) return

    if (event.key === Qt.Key_Left) {
      root.navigateToDate(Cal.shiftDate(root.selectedDateStr, -1), false)
      event.accepted = true
    } else if (event.key === Qt.Key_Right) {
      root.navigateToDate(Cal.shiftDate(root.selectedDateStr, 1), false)
      event.accepted = true
    } else if (event.key === Qt.Key_Up) {
      root.navigateToDate(Cal.shiftDate(root.selectedDateStr, -7), false)
      event.accepted = true
    } else if (event.key === Qt.Key_Down) {
      root.navigateToDate(Cal.shiftDate(root.selectedDateStr, 7), false)
      event.accepted = true
    } else if (event.key === Qt.Key_PageUp) {
      if (event.modifiers & Qt.ShiftModifier) root.requestMonth(root.viewYear - 1, root.viewMonth)
      else root.prevMonth()
      event.accepted = true
    } else if (event.key === Qt.Key_PageDown) {
      if (event.modifiers & Qt.ShiftModifier) root.requestMonth(root.viewYear + 1, root.viewMonth)
      else root.nextMonth()
      event.accepted = true
    } else if (event.key === Qt.Key_T) {
      root.jumpToToday()
      event.accepted = true
    } else if (event.key === Qt.Key_N) {
      root.openNewEvent(root.selectedDateStr)
      event.accepted = true
    } else if (event.key === Qt.Key_1) {
      root.rightMode = "DAY"
      event.accepted = true
    } else if (event.key === Qt.Key_2) {
      root.rightMode = "UPCOMING"
      event.accepted = true
    } else if (event.key === Qt.Key_3) {
      root.rightMode = "HOLIDAYS"
      event.accepted = true
    }
  }

  // ===========================================================================
  // Hybrid Split Cockpit Layout (Left Permanent Calendar + Right Mode Switcher)
  // ===========================================================================
  RowLayout {
    anchors.fill: parent
    spacing: 10

    // Left Bento Card: Permanent Interactive Month Matrix + Quick Month/Year Picker
    MonthGridView {
      id: monthGrid
      Layout.preferredWidth: 284
      Layout.fillHeight: true
      ipc: root.ipc
      viewYear: root.viewYear
      viewMonth: root.viewMonth
      selectedDateStr: root.selectedDateStr
      todayStr: root.todayStr
      allEvents: root.allEvents

      onDateSelected: dateStr => {
        root.navigateToDate(dateStr, !root.editorOpen)
      }
      onDayDoubleClicked: dateStr => {
        root.navigateToDate(dateStr, false)
        root.openNewEvent(dateStr)
      }
      onPrevMonthRequested: root.prevMonth()
      onNextMonthRequested: root.nextMonth()
      onJumpToTodayRequested: root.jumpToToday()
      onMonthYearPicked: (year, month) => {
        root.requestMonth(year, month)
      }
    }

    // Right Bento Card: Switchable Gün | Yaklaşan | Tatiller + Inline Editor
    DayDetailView {
      id: rightPane
      Layout.fillWidth: true
      Layout.fillHeight: true
      ipc: root.ipc
      selectedDateStr: root.selectedDateStr
      todayStr: root.todayStr
      viewYear: root.viewYear
      allEvents: root.allEvents
      rightMode: root.rightMode
      editorOpen: root.editorOpen
      editingEvent: root.editingEvent

      onModeChangedRequested: mode => {
        root.rightMode = mode
        if (mode === "HOLIDAYS" && root.ipc) {
          root.ipc.requestHolidays(root.viewYear)
        }
      }
      onJumpToDateRequested: dateStr => {
        root.navigateToDate(dateStr, true)
      }
      onOpenNewEventRequested: root.openNewEvent(root.selectedDateStr)
      onOpenEditEventRequested: evt => root.openEditEvent(evt)
      onCloseEditorRequested: root.closeEditor()
    }
  }
}
