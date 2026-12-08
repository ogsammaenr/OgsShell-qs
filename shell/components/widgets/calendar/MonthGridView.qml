import QtQuick
import QtQuick.Layouts
import "../../.."
import "CalendarHelper.js" as Cal

Rectangle {
  id: root

  required property var ipc
  property int viewYear: new Date().getFullYear()
  property int viewMonth: new Date().getMonth() + 1 // 1-12
  property string selectedDateStr: Cal.todayString()
  property string todayStr: Cal.todayString()
  property var allEvents: []
  property bool showMonthPicker: false
  property int pickerYear: viewYear

  signal dateSelected(string dateStr)
  signal dayDoubleClicked(string dateStr)
  signal prevMonthRequested()
  signal nextMonthRequested()
  signal jumpToTodayRequested()
  signal monthYearPicked(int year, int month)

  radius: 18
  color: Style.surface
  border.color: Style.borderSubtle
  border.width: 1
  clip: true

  onViewYearChanged: {
    if (!showMonthPicker) pickerYear = viewYear
  }

  // Debounce wheel navigation so trackpad scroll doesn't skip multiple months
  property bool wheelCooldown: false
  Timer {
    id: wheelTimer
    interval: 150
    repeat: false
    onTriggered: root.wheelCooldown = false
  }

  // Precomputed holidays map for current month + neighboring boundary years
  readonly property var holidayMap: {
    let years = [root.viewYear]
    if (root.viewMonth === 1) years.push(root.viewYear - 1)
    if (root.viewMonth === 12) years.push(root.viewYear + 1)
    let ipcH = (root.ipc && root.ipc.holidays) ? root.ipc.holidays : []
    let mH = (root.ipc && root.ipc.currentMonthData && root.ipc.currentMonthData.holidays) ? root.ipc.currentMonthData.holidays : []
    return Cal.buildHolidayMap(years, ipcH, mH)
  }

  // Events grouped by dateStr for O(1) dot rendering (with up to 3 semantic color tokens)
  readonly property var eventsByDate: {
    let map = {}
    let list = root.allEvents || []
    for (let i = 0; i < list.length; i++) {
      let e = list[i]
      if (!e || !e.date) continue
      if (!map[e.date]) map[e.date] = []
      map[e.date].push(e)
    }
    return map
  }

  // 42-day matrix (6 weeks x 7 days)
  readonly property var daysModel: {
    let firstDayOfMonth = new Date(root.viewYear, root.viewMonth - 1, 1)
    let startDayOfWeek = firstDayOfMonth.getDay() // 0 = Sunday
    let offset = startDayOfWeek === 0 ? 6 : startDayOfWeek - 1 // 0 = Monday

    let daysInCurrentMonth = new Date(root.viewYear, root.viewMonth, 0).getDate()
    let daysInPrevMonth = new Date(root.viewYear, root.viewMonth - 1, 0).getDate()

    let list = []
    let hMap = root.holidayMap
    let eMap = root.eventsByDate

    for (let i = 0; i < 42; i++) {
      let dayNum = 0
      let isCurMonth = false
      let itemDateStr = ""

      if (i < offset) {
        dayNum = daysInPrevMonth - (offset - i - 1)
        let prevM = root.viewMonth === 1 ? 12 : root.viewMonth - 1
        let prevY = root.viewMonth === 1 ? root.viewYear - 1 : root.viewYear
        itemDateStr = prevY + "-" + Cal.pad2(prevM) + "-" + Cal.pad2(dayNum)
      } else if (i < offset + daysInCurrentMonth) {
        dayNum = i - offset + 1
        isCurMonth = true
        itemDateStr = root.viewYear + "-" + Cal.pad2(root.viewMonth) + "-" + Cal.pad2(dayNum)
      } else {
        dayNum = i - (offset + daysInCurrentMonth) + 1
        let nextM = root.viewMonth === 12 ? 1 : root.viewMonth + 1
        let nextY = root.viewMonth === 12 ? root.viewYear + 1 : root.viewYear
        itemDateStr = nextY + "-" + Cal.pad2(nextM) + "-" + Cal.pad2(dayNum)
      }

      let col = i % 7
      let dayEvents = eMap[itemDateStr] || []
      let dotTokens = []
      for (let j = 0; j < dayEvents.length && dotTokens.length < 3; j++) {
        dotTokens.push(dayEvents[j].color || "cyan")
      }

      list.push({
        "day": dayNum,
        "isCurrentMonth": isCurMonth,
        "dateStr": itemDateStr,
        "isToday": itemDateStr === root.todayStr,
        "isWeekend": col >= 5,
        "holiday": hMap[itemDateStr] || null,
        "eventCount": dayEvents.length,
        "dotTokens": dotTokens
      })
    }
    return list
  }

  // Month picker summary metadata for each of the 12 months in pickerYear
  readonly property var monthPickerSummary: {
    let y = root.pickerYear
    let hList = Cal.getBuiltInHolidaysForYear(y)
    let monthHasNational = {}
    let monthHasReligious = {}
    let monthHasEvents = {}

    for (let i = 0; i < hList.length; i++) {
      let m = parseInt(hList[i].date.substring(5, 7), 10)
      if (hList[i].type === "religious" || hList[i].is_half_day) monthHasReligious[m] = true
      else monthHasNational[m] = true
    }

    let evs = root.allEvents || []
    let yPrefix = y + "-"
    for (let j = 0; j < evs.length; j++) {
      if (evs[j] && evs[j].date && evs[j].date.indexOf(yPrefix) === 0) {
        let em = parseInt(evs[j].date.substring(5, 7), 10)
        monthHasEvents[em] = true
      }
    }

    let res = []
    let now = new Date()
    let curY = now.getFullYear()
    let curM = now.getMonth() + 1
    for (let mIdx = 1; mIdx <= 12; mIdx++) {
      res.push({
        "month": mIdx,
        "name": Cal.monthNames[mIdx - 1],
        "isCurrent": (y === curY && mIdx === curM),
        "isViewing": (y === root.viewYear && mIdx === root.viewMonth),
        "hasNational": !!monthHasNational[mIdx],
        "hasReligious": !!monthHasReligious[mIdx],
        "hasEvents": !!monthHasEvents[mIdx]
      })
    }
    return res
  }

  readonly property bool isOnTodayView: {
    let t = Cal.parseDate(root.todayStr)
    return root.selectedDateStr === root.todayStr && root.viewYear === t.getFullYear() && root.viewMonth === (t.getMonth() + 1)
  }

  readonly property var selectedHoliday: root.holidayMap[root.selectedDateStr] || null

  function resolveHolidayAccent(hol) {
    if (!hol) return Style.accentRed
    if (hol.is_half_day) return Style.accentYellow
    if (hol.type === "religious") return Style.accentMagenta
    return Style.accentRed
  }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: 12
    spacing: 8

    // =========================================================================
    // Top Header: Month/Year Picker Pill + Today Pill + Prev/Next
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      Layout.preferredHeight: 28
      spacing: 6

      // Clickable Month & Year Selector Pill
      Rectangle {
        Layout.preferredHeight: 28
        Layout.preferredWidth: monthLabelRow.implicitWidth + 18
        radius: 10
        color: root.showMonthPicker
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.20)
          : (monthPillHover.hovered ? Style.surfaceHover : Style.surfaceVariant)
        border.color: root.showMonthPicker
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.45)
          : Style.borderSubtle
        border.width: 1

        Behavior on color { ColorAnimation { duration: 140 } }

        Row {
          id: monthLabelRow
          anchors.centerIn: parent
          spacing: 5

          Text {
            text: Cal.monthNames[root.viewMonth - 1] + " " + root.viewYear
            font.family: Style.fontDisplay
            font.pixelSize: 13
            font.weight: Font.Bold
            color: Style.textPrimary
          }

          Text {
            text: root.showMonthPicker ? "▴" : "▾"
            font.pixelSize: 10
            font.weight: Font.Bold
            color: Style.accent
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        HoverHandler { id: monthPillHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
          onTapped: {
            root.pickerYear = root.viewYear
            root.showMonthPicker = !root.showMonthPicker
          }
        }
      }

      Item { Layout.fillWidth: true }

      // Today Pill Button
      Rectangle {
        Layout.preferredHeight: 24
        Layout.preferredWidth: todayTxt.implicitWidth + 14
        radius: 12
        color: root.isOnTodayView
          ? Style.surfaceVariant
          : (todayHover.hovered
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.28)
              : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16))
        border.color: root.isOnTodayView
          ? Style.borderSubtle
          : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.42)
        border.width: 1

        Text {
          id: todayTxt
          anchors.centerIn: parent
          text: "Bugün"
          font.family: Style.fontText
          font.pixelSize: 10
          font.weight: Font.DemiBold
          color: root.isOnTodayView ? Style.textSecondary : Style.accent
        }

        HoverHandler { id: todayHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
          onTapped: {
            root.showMonthPicker = false
            root.jumpToTodayRequested()
          }
        }
      }

      // Prev Month / Year Circle
      Rectangle {
        width: 24
        height: 24
        radius: 12
        color: prevHover.hovered ? Style.surfaceHover : Style.surfaceVariant

        Text {
          anchors.centerIn: parent
          text: "‹"
          font.pixelSize: 15
          color: Style.textPrimary
        }

        HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
          onTapped: {
            if (root.showMonthPicker) root.pickerYear--
            else root.prevMonthRequested()
          }
        }
      }

      // Next Month / Year Circle
      Rectangle {
        width: 24
        height: 24
        radius: 12
        color: nextHover.hovered ? Style.surfaceHover : Style.surfaceVariant

        Text {
          anchors.centerIn: parent
          text: "›"
          font.pixelSize: 15
          color: Style.textPrimary
        }

        HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
          onTapped: {
            if (root.showMonthPicker) root.pickerYear++
            else root.nextMonthRequested()
          }
        }
      }
    }

    // =========================================================================
    // BODY: Either 42-Day Month Matrix OR Quick 3×4 Month/Year Picker
    // =========================================================================
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      // -----------------------------------------------------------------------
      // VIEW A: Interactive Month Grid
      // -----------------------------------------------------------------------
      ColumnLayout {
        anchors.fill: parent
        spacing: 5
        visible: !root.showMonthPicker

        // Weekday Headers
        RowLayout {
          Layout.fillWidth: true
          spacing: 2

          Repeater {
            model: Cal.weekdayShort

            delegate: Text {
              required property string modelData
              required property int index

              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              text: modelData
              font.family: Style.fontText
              font.pixelSize: 10
              font.weight: Font.Bold
              color: index >= 5
                ? Qt.rgba(Style.accentYellow.r, Style.accentYellow.g, Style.accentYellow.b, 0.80)
                : Style.textMuted
            }
          }
        }

        // Subtle Hairline Divider
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 1
          color: Style.borderSubtle
        }

        // 6x7 Day Cells Grid + Wheel Month Switcher
        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          WheelHandler {
            onWheel: event => {
              if (root.wheelCooldown) return
              if (Math.abs(event.angleDelta.y) < 15) return
              root.wheelCooldown = true
              wheelTimer.restart()
              if (event.angleDelta.y > 0) root.prevMonthRequested()
              else root.nextMonthRequested()
            }
          }

          GridLayout {
            anchors.fill: parent
            columns: 7
            rows: 6
            rowSpacing: 3
            columnSpacing: 3

            Repeater {
              model: root.daysModel

              delegate: Rectangle {
                id: dayCell
                required property var modelData

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 9

                readonly property bool isSelected: modelData.dateStr === root.selectedDateStr
                readonly property bool isToday: modelData.isToday
                readonly property var hol: modelData.holiday
                readonly property bool isHoliday: hol !== null
                readonly property color holColor: root.resolveHolidayAccent(hol)
                readonly property color selectedInk: Cal.contrastTextOn(Style.accent)
                readonly property bool hasDots: isHoliday || modelData.eventCount > 0

                color: {
                  if (isSelected) return Style.accent
                  if (cellMouse.containsMouse) return Style.surfaceHover
                  if (isToday) return Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)
                  if (isHoliday && modelData.isCurrentMonth) return Qt.rgba(holColor.r, holColor.g, holColor.b, 0.12)
                  return "transparent"
                }

                border.color: {
                  if (isSelected) return Style.accent
                  if (isToday) return Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.65)
                  if (isHoliday && modelData.isCurrentMonth) return Qt.rgba(holColor.r, holColor.g, holColor.b, 0.34)
                  return "transparent"
                }
                border.width: (isToday && !isSelected) ? 1.2 : ((isHoliday && modelData.isCurrentMonth && !isSelected) ? 1 : 0)

                Behavior on color { ColorAnimation { duration: 110 } }

                Text {
                  anchors.centerIn: parent
                  anchors.verticalCenterOffset: dayCell.hasDots ? -2.5 : 0
                  text: modelData.day
                  font.family: Style.fontDisplay
                  font.pixelSize: 12
                  font.features: ({ "tnum": 1 })
                  font.weight: (dayCell.isSelected || dayCell.isToday || dayCell.isHoliday) ? Font.Bold : Font.Medium
                  color: {
                    if (dayCell.isSelected) return dayCell.selectedInk
                    if (dayCell.isToday) return Style.accent
                    if (dayCell.isHoliday && modelData.isCurrentMonth) return dayCell.holColor
                    if (dayCell.isHoliday && !modelData.isCurrentMonth) return Qt.rgba(dayCell.holColor.r, dayCell.holColor.g, dayCell.holColor.b, 0.55)
                    if (!modelData.isCurrentMonth) return Qt.rgba(Style.textMuted.r, Style.textMuted.g, Style.textMuted.b, 0.65)
                    if (modelData.isWeekend) return Style.textSecondary
                    return Style.textPrimary
                  }
                }

                // Multi-color category dots + holiday indicator dot
                Row {
                  anchors.bottom: parent.bottom
                  anchors.bottomMargin: 3
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: 2.5
                  visible: dayCell.hasDots

                  // Holiday Dot
                  Rectangle {
                    visible: dayCell.isHoliday
                    width: 3.5
                    height: 3.5
                    radius: 1.75
                    color: dayCell.isSelected
                      ? Qt.rgba(dayCell.selectedInk.r, dayCell.selectedInk.g, dayCell.selectedInk.b, 0.90)
                      : dayCell.holColor
                  }

                  // Event Category Dots (up to 3)
                  Repeater {
                    model: modelData.dotTokens
                    delegate: Rectangle {
                      required property string modelData
                      required property int index
                      width: 3.5
                      height: 3.5
                      radius: 1.75
                      color: {
                        let _t = Style.activeThemeId
                        if (dayCell.isSelected) {
                          return Qt.rgba(dayCell.selectedInk.r, dayCell.selectedInk.g, dayCell.selectedInk.b, index === 0 ? 0.90 : 0.58)
                        }
                        return Cal.resolveEventColor(modelData, Style)
                      }
                    }
                  }
                }

                MouseArea {
                  id: cellMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.dateSelected(modelData.dateStr)
                  onDoubleClicked: root.dayDoubleClicked(modelData.dateStr)
                }
              }
            }
          }
        }

        // Bottom Contextual Strip (Selected Holiday Banner OR Keyboard Hint Bar)
        Rectangle {
          id: bottomContextStrip
          Layout.fillWidth: true
          Layout.preferredHeight: 26
          radius: 9
          readonly property color stripAccent: root.selectedHoliday ? root.resolveHolidayAccent(root.selectedHoliday) : Style.textMuted

          color: root.selectedHoliday
            ? Qt.rgba(stripAccent.r, stripAccent.g, stripAccent.b, 0.14)
            : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.04)
          border.color: root.selectedHoliday
            ? Qt.rgba(stripAccent.r, stripAccent.g, stripAccent.b, 0.34)
            : "transparent"
          border.width: root.selectedHoliday ? 1 : 0

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6

            Rectangle {
              visible: root.selectedHoliday !== null
              width: 5
              height: 5
              radius: 2.5
              color: bottomContextStrip.stripAccent
            }

            Text {
              Layout.fillWidth: true
              horizontalAlignment: root.selectedHoliday ? Text.AlignLeft : Text.AlignHCenter
              text: {
                if (root.selectedHoliday) {
                  let tag = root.selectedHoliday.is_half_day ? "Yarım Gün" : (root.selectedHoliday.type === "religious" ? "Dini" : "Resmi")
                  return root.selectedHoliday.name + " · " + tag
                }
                return "Scroll: Ay  ·  ←↑↓→: Gün  ·  T: Bugün  ·  N: Yeni"
              }
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: root.selectedHoliday ? Font.DemiBold : Font.Normal
              color: root.selectedHoliday ? bottomContextStrip.stripAccent : Style.textMuted
              elide: Text.ElideRight
            }
          }
        }
      }

      // -----------------------------------------------------------------------
      // VIEW B: Quick 3×4 Month & Year Jump Picker
      // -----------------------------------------------------------------------
      ColumnLayout {
        anchors.fill: parent
        spacing: 8
        visible: root.showMonthPicker

        // Year Display Strip
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 30
          radius: 10
          color: Style.surfaceVariant
          border.color: Style.borderSubtle
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8

            Text {
              text: "‹ " + (root.pickerYear - 1)
              font.family: Style.fontText
              font.pixelSize: 10
              color: Style.textMuted
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pickerYear--
              }
            }

            Text {
              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              text: "" + root.pickerYear
              font.family: Style.fontDisplay
              font.pixelSize: 14
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
              color: Style.textPrimary
            }

            Text {
              text: (root.pickerYear + 1) + " ›"
              font.family: Style.fontText
              font.pixelSize: 10
              color: Style.textMuted
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pickerYear++
              }
            }
          }
        }

        // 3×4 Month Bento Grid
        GridLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          columns: 3
          rows: 4
          rowSpacing: 6
          columnSpacing: 6

          Repeater {
            model: root.monthPickerSummary

            delegate: Rectangle {
              required property var modelData
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: 11

              color: modelData.isViewing
                ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
                : (mHover.hovered ? Style.surfaceHover : Style.surfaceVariant)
              border.color: modelData.isViewing
                ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.58)
                : (modelData.isCurrent ? Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, 0.42) : Style.borderSubtle)
              border.width: 1

              Column {
                anchors.centerIn: parent
                spacing: 3

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: modelData.name
                  font.family: Style.fontText
                  font.pixelSize: 11
                  font.weight: (modelData.isViewing || modelData.isCurrent) ? Font.Bold : Font.Medium
                  color: modelData.isViewing ? Style.textPrimary : (modelData.isCurrent ? Style.accentCyan : Style.textPrimary)
                }

                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: 3
                  visible: modelData.hasNational || modelData.hasReligious || modelData.hasEvents

                  Rectangle { visible: modelData.hasNational; width: 3.5; height: 3.5; radius: 1.75; color: Style.accentRed }
                  Rectangle { visible: modelData.hasReligious; width: 3.5; height: 3.5; radius: 1.75; color: Style.accentYellow }
                  Rectangle { visible: modelData.hasEvents; width: 3.5; height: 3.5; radius: 1.75; color: Style.accentCyan }
                }
              }

              HoverHandler { id: mHover; cursorShape: Qt.PointingHandCursor }
              TapHandler {
                onTapped: {
                  root.showMonthPicker = false
                  root.monthYearPicked(root.pickerYear, modelData.month)
                }
              }
            }
          }
        }

        // Compact Legend
        RowLayout {
          Layout.fillWidth: true
          spacing: 10

          Row {
            spacing: 4
            Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accentRed; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "Resmi"; font.pixelSize: 9; color: Style.textMuted }
          }
          Row {
            spacing: 4
            Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accentYellow; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "Dini/Arefe"; font.pixelSize: 9; color: Style.textMuted }
          }
          Row {
            spacing: 4
            Rectangle { width: 5; height: 5; radius: 2.5; color: Style.accentCyan; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "Etkinlik"; font.pixelSize: 9; color: Style.textMuted }
          }
          Item { Layout.fillWidth: true }
        }
      }
    }
  }
}
