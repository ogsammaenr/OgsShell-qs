import QtQuick
import QtQuick.Layouts
import "../../.."
import "CalendarHelper.js" as Cal

Rectangle {
  id: root

  required property var ipc
  property string selectedDateStr: Cal.todayString()
  property string todayStr: Cal.todayString()
  property int viewYear: new Date().getFullYear()
  property var allEvents: []
  property string rightMode: "DAY" // "DAY" | "UPCOMING" | "HOLIDAYS"
  property bool editorOpen: false
  property var editingEvent: null
  property string holidayFilter: "all" // "all" | "national" | "religious"

  readonly property bool textInputFocused: quickAddInput.activeFocus || root.editorOpen

  signal modeChangedRequested(string mode)
  signal jumpToDateRequested(string dateStr)
  signal openNewEventRequested()
  signal openEditEventRequested(var evt)
  signal closeEditorRequested()

  radius: 18
  color: Style.surface
  border.color: Style.borderSubtle
  border.width: 1
  clip: true

  function openEditorForEvent(evt, dateStr) {
    editorPane.loadFromEvent(evt, dateStr)
  }

  onSelectedDateStrChanged: {
    if (root.editorOpen) {
      editorPane.targetDateStr = root.selectedDateStr
    }
  }

  // Resolve active holiday for selectedDateStr
  readonly property var selectedHoliday: {
    let ipcH = (root.ipc && root.ipc.holidays) ? root.ipc.holidays : []
    let mH = (root.ipc && root.ipc.currentMonthData && root.ipc.currentMonthData.holidays) ? root.ipc.currentMonthData.holidays : []
    return Cal.getHolidayForDate(root.selectedDateStr, ipcH, mH)
  }

  // Events for currently selected day (sorted)
  readonly property var eventsForSelectedDay: {
    let list = []
    let evs = root.allEvents || []
    for (let i = 0; i < evs.length; i++) {
      if (evs[i] && evs[i].date === root.selectedDateStr) {
        list.push(evs[i])
      }
    }
    return Cal.sortEventsForDay(list)
  }

  readonly property int activeDayEventCount: {
    let c = 0
    for (let i = 0; i < eventsForSelectedDay.length; i++) {
      if (!eventsForSelectedDay[i].completed) c++
    }
    return c
  }

  // Flattened upcoming agenda rows (headers + upcoming incomplete events)
  readonly property var upcomingRows: Cal.buildUpcomingAgenda(root.allEvents || [], root.todayStr)

  readonly property int upcomingEventCount: {
    let c = 0
    for (let i = 0; i < upcomingRows.length; i++) {
      if (!upcomingRows[i].isHeader) c++
    }
    return c
  }

  // Upcoming Turkish holidays across current + next year
  readonly property var upcomingHolidays: {
    let ipcH = (root.ipc && root.ipc.holidays) ? root.ipc.holidays : []
    let mH = (root.ipc && root.ipc.currentMonthData && root.ipc.currentMonthData.holidays) ? root.ipc.currentMonthData.holidays : []
    return Cal.getUpcomingHolidays(root.todayStr, ipcH, mH, root.holidayFilter)
  }

  readonly property int activeModeIndex: {
    if (root.rightMode === "UPCOMING") return 1
    if (root.rightMode === "HOLIDAYS") return 2
    return 0
  }

  readonly property color activeModeAccent: root.rightMode === "HOLIDAYS" ? Style.accentRed : Style.accent

  function resolveHolidayColor(hol) {
    if (!hol) return Style.accentRed
    if (hol.is_half_day) return Style.accentYellow
    if (hol.type === "religious") return Style.accentMagenta
    return Style.accentRed
  }

  function submitQuickAdd() {
    let title = quickAddInput.text.trim()
    if (title.length === 0 || !root.ipc) return
    root.ipc.addCalendarEvent(title, root.selectedDateStr, "12:00", 15, "", false, "accent")
    quickAddInput.text = ""
  }

  // ===========================================================================
  // VIEW A: INLINE EVENT EDITOR (Replaces right card while keeping left grid live)
  // ===========================================================================
  EventEditorPane {
    id: editorPane
    anchors.fill: parent
    ipc: root.ipc
    targetDateStr: root.selectedDateStr
    editingEvent: root.editingEvent
    visible: root.editorOpen
    onClosed: root.closeEditorRequested()
    onSaved: root.closeEditorRequested()
  }

  // ===========================================================================
  // VIEW B: SWITCHABLE RIGHT PANE (Gün | Yaklaşan | Tatiller)
  // ===========================================================================
  ColumnLayout {
    anchors.fill: parent
    anchors.margins: 10
    spacing: 8
    visible: !root.editorOpen

    // -------------------------------------------------------------------------
    // Top Compact 3-Way Spring-Animated Mode Switcher Pill
    // -------------------------------------------------------------------------
    Rectangle {
      id: switcherTrack
      Layout.fillWidth: true
      Layout.preferredHeight: 28
      radius: 14
      color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.05)
      border.color: Style.borderSubtle
      border.width: 1

      // Sliding Theme-Tinted Capsule
      Rectangle {
        id: switcherThumb
        y: 3
        height: parent.height - 6
        width: (switcherTrack.width - 6) / 3
        x: 3 + (root.activeModeIndex * width)
        radius: 11
        color: Qt.rgba(root.activeModeAccent.r, root.activeModeAccent.g, root.activeModeAccent.b, 0.22)
        border.color: Qt.rgba(root.activeModeAccent.r, root.activeModeAccent.g, root.activeModeAccent.b, 0.45)
        border.width: 1

        Behavior on x {
          SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 }
        }
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
      }

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 3
        anchors.rightMargin: 3
        spacing: 0

        Repeater {
          model: [
            { "id": "DAY",      "label": "Gün" },
            { "id": "UPCOMING", "label": "Yaklaşan" },
            { "id": "HOLIDAYS", "label": "Tatiller" }
          ]

          delegate: Item {
            required property var modelData
            readonly property bool isSel: root.rightMode === modelData.id

            Layout.fillWidth: true
            Layout.fillHeight: true

            Row {
              anchors.centerIn: parent
              spacing: 4

              Text {
                text: modelData.label
                font.family: Style.fontText
                font.pixelSize: 11
                font.weight: isSel ? Font.DemiBold : Font.Medium
                color: isSel ? Style.textPrimary : (segHover.hovered ? Style.textPrimary : Style.textSecondary)
                Behavior on color { ColorAnimation { duration: 120 } }
              }

              // Subtle count badge on Yaklaşan when > 0
              Rectangle {
                visible: modelData.id === "UPCOMING" && root.upcomingEventCount > 0
                width: Math.max(15, upBadgeTxt.implicitWidth + 6)
                height: 14
                radius: 7
                anchors.verticalCenter: parent.verticalCenter
                color: isSel
                  ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.32)
                  : Style.surfaceVariant

                Text {
                  id: upBadgeTxt
                  anchors.centerIn: parent
                  text: root.upcomingEventCount > 99 ? "99+" : ("" + root.upcomingEventCount)
                  font.family: Style.fontDisplay
                  font.pixelSize: 9
                  font.weight: Font.Bold
                  font.features: ({ "tnum": 1 })
                  color: isSel ? Style.accent : Style.textMuted
                }
              }
            }

            HoverHandler { id: segHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.modeChangedRequested(modelData.id) }
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // MODE 1: DAY AGENDA (Gün)
    // -------------------------------------------------------------------------
    ColumnLayout {
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: 7
      visible: root.rightMode === "DAY"

      // Selected Day Header + Add Button
      RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 2
        Layout.rightMargin: 2
        spacing: 6

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1

          Text {
            text: Cal.formatTurkishDayTitle(root.selectedDateStr)
            font.family: Style.fontDisplay
            font.pixelSize: 14
            font.weight: Font.Bold
            color: Style.textPrimary
            elide: Text.ElideRight
            Layout.fillWidth: true
          }

          Text {
            text: {
              let rel = Cal.formatRelativeDayLabel(root.selectedDateStr, root.todayStr)
              let wk = "H" + Cal.isoWeekNumber(root.selectedDateStr)
              let cnt = root.eventsForSelectedDay.length === 0
                ? "Etkinlik yok"
                : (root.activeDayEventCount > 0 ? (root.activeDayEventCount + " aktif") : "Tümü tamamlandı")
              return rel + " · " + wk + " · " + cnt
            }
            font.family: Style.fontText
            font.pixelSize: 10
            font.weight: Font.Medium
            color: root.selectedDateStr === root.todayStr ? Style.accent : Style.textMuted
            elide: Text.ElideRight
            Layout.fillWidth: true
          }
        }

        // + New Event Button
        Rectangle {
          width: 26
          height: 26
          radius: 9
          color: addBtnHover.hovered ? Style.accentHover : Style.accent

          Behavior on color { ColorAnimation { duration: 120 } }

          Text {
            anchors.centerIn: parent
            text: "+"
            font.family: Style.fontDisplay
            font.pixelSize: 16
            font.weight: Font.Bold
            color: Cal.contrastTextOn(Style.accent)
          }

          HoverHandler { id: addBtnHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.openNewEventRequested() }
        }
      }

      // Hairline Divider
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Style.borderSubtle
      }

      // Holiday Banner Card (if selected day is a holiday)
      Rectangle {
        id: holidayBannerCard
        visible: root.selectedHoliday !== null
        Layout.fillWidth: true
        Layout.preferredHeight: 38
        radius: 11
        readonly property color hColor: root.resolveHolidayColor(root.selectedHoliday)

        color: Qt.rgba(hColor.r, hColor.g, hColor.b, 0.14)
        border.color: Qt.rgba(hColor.r, hColor.g, hColor.b, 0.36)
        border.width: 1

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 9
          anchors.rightMargin: 9
          spacing: 8

          Rectangle {
            width: 3
            height: 20
            radius: 1.5
            color: holidayBannerCard.hColor
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
              text: root.selectedHoliday ? root.selectedHoliday.name : ""
              font.family: Style.fontText
              font.pixelSize: 11
              font.weight: Font.DemiBold
              color: Style.textPrimary
              elide: Text.ElideRight
              Layout.fillWidth: true
            }

            Text {
              text: {
                if (!root.selectedHoliday) return ""
                if (root.selectedHoliday.is_half_day) return "Yarım Gün · Arefe"
                return root.selectedHoliday.type === "religious" ? "Dini Bayram" : "Resmi Tatil"
              }
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              color: holidayBannerCard.hColor
            }
          }
        }
      }

      // Day Events List
      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        // Clean Empty State
        Column {
          anchors.centerIn: parent
          spacing: 4
          visible: dayEventsList.count === 0

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Planlanmış etkinlik yok"
            font.family: Style.fontText
            font.pixelSize: 11
            font.weight: Font.Medium
            color: Style.textSecondary
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Aşağıdan hızlıca ekleyin veya + basın"
            font.family: Style.fontText
            font.pixelSize: 10
            color: Style.textMuted
          }
        }

        ListView {
          id: dayEventsList
          anchors.fill: parent
          spacing: 6
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          model: root.eventsForSelectedDay

          delegate: Rectangle {
            id: evtCard
            required property var modelData
            readonly property bool isDone: !!modelData.completed
            readonly property bool hasDesc: !!(modelData.description && modelData.description.trim().length > 0)
            readonly property color catColor: {
              let _t = Style.activeThemeId
              return Cal.resolveEventColor(modelData.color, Style)
            }

            width: dayEventsList.width
            height: hasDesc ? 56 : 44
            radius: 11
            color: isDone
              ? Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.025)
              : (cardMouse.containsMouse || cbMouse.containsMouse || delMouse.containsMouse ? Style.surfaceHover : Style.surfaceVariant)
            border.color: isDone ? Style.borderSubtle : (cardMouse.containsMouse ? Style.borderHover : Style.borderSubtle)
            border.width: 1

            Behavior on color { ColorAnimation { duration: 110 } }

            // Background MouseArea for editing (child MouseAreas cleanly intercept without bubbling)
            MouseArea {
              id: cardMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openEditEventRequested(evtCard.modelData)
            }

            // Left Category Color Stripe
            Rectangle {
              x: 0
              y: 8
              width: 3.5
              height: parent.height - 16
              radius: 1.75
              color: evtCard.isDone ? Qt.rgba(evtCard.catColor.r, evtCard.catColor.g, evtCard.catColor.b, 0.40) : evtCard.catColor
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 11
              anchors.rightMargin: 8
              spacing: 8

              // Interactive Checkbox
              Rectangle {
                width: 15
                height: 15
                radius: 4.5
                color: evtCard.isDone ? Style.accentGreen : "transparent"
                border.color: evtCard.isDone ? Style.accentGreen : (cbMouse.containsMouse ? Style.accent : Style.textMuted)
                border.width: 1.3

                Text {
                  anchors.centerIn: parent
                  visible: evtCard.isDone
                  text: "✓"
                  font.pixelSize: 10
                  font.weight: Font.Bold
                  color: Cal.contrastTextOn(Style.accentGreen)
                }

                MouseArea {
                  id: cbMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (root.ipc) root.ipc.toggleCalendarEvent(evtCard.modelData.id, !evtCard.isDone)
                  }
                }
              }

              // Content Column
              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: modelData.title || ""
                  font.family: Style.fontText
                  font.pixelSize: 11
                  font.weight: evtCard.isDone ? Font.Normal : Font.DemiBold
                  font.strikeout: evtCard.isDone
                  color: evtCard.isDone ? Style.textMuted : Style.textPrimary
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Text {
                  visible: evtCard.hasDesc
                  text: modelData.description || ""
                  font.family: Style.fontText
                  font.pixelSize: 10
                  color: Style.textMuted
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                // Meta Row: All-Day Pill OR Time + Reminder
                Row {
                  spacing: 6

                  Rectangle {
                    visible: !!modelData.all_day
                    width: allDayLbl.implicitWidth + 10
                    height: 13
                    radius: 6.5
                    color: Qt.rgba(evtCard.catColor.r, evtCard.catColor.g, evtCard.catColor.b, 0.20)

                    Text {
                      id: allDayLbl
                      anchors.centerIn: parent
                      text: "Tüm Gün"
                      font.family: Style.fontText
                      font.pixelSize: 8
                      font.weight: Font.Bold
                      color: evtCard.catColor
                    }
                  }

                  Text {
                    visible: !modelData.all_day && !!(modelData.time && modelData.time.length > 0)
                    text: {
                      let rem = Cal.formatReminderShort(modelData.notify_before_minutes, false)
                      return evtCard.isDone ? (modelData.time + " · Tamamlandı") : (modelData.time + " · " + rem)
                    }
                    font.family: Style.fontDisplay
                    font.pixelSize: 9
                    font.weight: Font.Medium
                    font.features: ({ "tnum": 1 })
                    color: evtCard.isDone ? Style.textMuted : evtCard.catColor
                  }
                }
              }

              // Subtle Delete Button on Hover
              Rectangle {
                visible: cardMouse.containsMouse || cbMouse.containsMouse || delMouse.containsMouse
                width: 20
                height: 20
                radius: 7
                color: delMouse.containsMouse
                  ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.22)
                  : "transparent"

                Text {
                  anchors.centerIn: parent
                  text: "✕"
                  font.pixelSize: 10
                  color: delMouse.containsMouse ? Style.accentRed : Style.textMuted
                }

                MouseArea {
                  id: delMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (root.ipc) root.ipc.deleteCalendarEvent(evtCard.modelData.id)
                  }
                }
              }
            }
          }
        }
      }

      // Bottom Inline Quick-Add Input Bar
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 32
        radius: 10
        color: Style.surfaceVariant
        border.color: quickAddInput.activeFocus ? Style.accent : Style.borderSubtle
        border.width: 1

        Behavior on border.color { ColorAnimation { duration: 140 } }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 4
          spacing: 6

          TextInput {
            id: quickAddInput
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: TextInput.AlignVCenter
            color: Style.textPrimary
            selectionColor: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35)
            selectedTextColor: Style.textPrimary
            font.family: Style.fontText
            font.pixelSize: 11
            selectByMouse: true
            clip: true
            onAccepted: root.submitQuickAdd()
            Keys.onEscapePressed: focus = false

            Text {
              anchors.fill: parent
              verticalAlignment: Text.AlignVCenter
              text: Cal.formatTurkishShortDate(root.selectedDateStr) + " için hızlı ekle..."
              font.family: Style.fontText
              font.pixelSize: 10
              color: Style.textMuted
              elide: Text.ElideRight
              visible: !quickAddInput.text && !quickAddInput.activeFocus
            }
          }

          Rectangle {
            id: quickSendBtn
            readonly property bool hasText: quickAddInput.text.trim().length > 0
            width: 24
            height: 24
            radius: 7
            color: quickSendBtn.hasText
              ? (quickSendHover.hovered ? Style.accentHover : Style.accent)
              : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)

            Text {
              anchors.centerIn: parent
              text: "↵"
              font.pixelSize: 12
              font.weight: Font.Bold
              color: quickSendBtn.hasText ? Cal.contrastTextOn(Style.accent) : Style.accent
            }

            HoverHandler { id: quickSendHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.submitQuickAdd() }
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // MODE 2: UPCOMING AGENDA (Yaklaşan)
    // -------------------------------------------------------------------------
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true
      visible: root.rightMode === "UPCOMING"
      clip: true

      // Empty State
      Column {
        anchors.centerIn: parent
        spacing: 8
        visible: upcomingList.count === 0

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: "Yaklaşan etkinlik yok"
          font.family: Style.fontText
          font.pixelSize: 12
          font.weight: Font.DemiBold
          color: Style.textSecondary
        }

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: emptyAddTxt.implicitWidth + 22
          height: 28
          radius: 10
          color: emptyAddHover.hovered ? Style.accentHover : Style.accent

          Text {
            id: emptyAddTxt
            anchors.centerIn: parent
            text: "+ Yeni Etkinlik"
            font.family: Style.fontText
            font.pixelSize: 11
            font.weight: Font.Bold
            color: Cal.contrastTextOn(Style.accent)
          }

          HoverHandler { id: emptyAddHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.openNewEventRequested() }
        }
      }

      ListView {
        id: upcomingList
        anchors.fill: parent
        spacing: 5
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.upcomingRows

        delegate: Item {
          id: upDelegate
          required property var modelData
          width: upcomingList.width
          height: modelData.isHeader ? 20 : 44

          // Group Date Header
          Text {
            visible: modelData.isHeader
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 3
            text: modelData.label || ""
            font.family: Style.fontText
            font.pixelSize: 9
            font.weight: Font.Bold
            font.letterSpacing: 0.6
            color: modelData.isToday ? Style.accent : Style.textMuted
          }

          // Event Row Card (Click -> jump left calendar to date)
          Rectangle {
            id: upCard
            visible: !modelData.isHeader
            anchors.fill: parent
            radius: 11
            color: (upCardMouse.containsMouse || upCbMouse.containsMouse) ? Style.surfaceHover : Style.surfaceVariant
            border.color: upCardMouse.containsMouse ? Style.borderHover : Style.borderSubtle
            border.width: 1

            readonly property var evt: modelData.event || ({})
            readonly property color stripeColor: {
              let _t = Style.activeThemeId
              return Cal.resolveEventColor(evt.color, Style)
            }

            MouseArea {
              id: upCardMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (upDelegate.modelData.date) root.jumpToDateRequested(upDelegate.modelData.date)
              }
            }

            Rectangle {
              x: 0
              y: 8
              width: 3.5
              height: parent.height - 16
              radius: 1.75
              color: upCard.stripeColor
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 11
              anchors.rightMargin: 9
              spacing: 8

              // Quick Complete Checkbox
              Rectangle {
                width: 14
                height: 14
                radius: 4.5
                color: "transparent"
                border.color: upCbMouse.containsMouse ? Style.accent : Style.textMuted
                border.width: 1.2

                MouseArea {
                  id: upCbMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (root.ipc && upCard.evt.id) {
                      root.ipc.toggleCalendarEvent(upCard.evt.id, true)
                    }
                  }
                }
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: upCard.evt.title || ""
                  font.family: Style.fontText
                  font.pixelSize: 11
                  font.weight: Font.DemiBold
                  color: Style.textPrimary
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Text {
                  text: {
                    let e = upCard.evt
                    if (!e || !e.id) return ""
                    if (e.description && e.description.trim().length > 0) return e.description
                    return Cal.formatReminderShort(e.notify_before_minutes, !!e.all_day)
                  }
                  font.family: Style.fontText
                  font.pixelSize: 9
                  color: Style.textMuted
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
              }

              Text {
                text: {
                  let e = upCard.evt
                  if (!e || !e.id) return ""
                  return e.all_day ? "Tüm Gün" : (e.time || "")
                }
                font.family: Style.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Bold
                font.features: ({ "tnum": 1 })
                color: upCard.stripeColor
              }
            }
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // MODE 3: HOLIDAYS (Tatiller — Click jumps left calendar to holiday!)
    // -------------------------------------------------------------------------
    ColumnLayout {
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: 7
      visible: root.rightMode === "HOLIDAYS"

      // Filter Pills + Online Sync Action
      RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
          model: [
            { "id": "all",       "label": "Tümü" },
            { "id": "national",  "label": "Milli" },
            { "id": "religious", "label": "Dini" }
          ]

          delegate: Rectangle {
            required property var modelData
            readonly property bool isSel: root.holidayFilter === modelData.id

            Layout.preferredHeight: 22
            Layout.preferredWidth: fTxt.implicitWidth + 14
            radius: 11
            color: isSel ? Style.surfaceHover : Style.surfaceVariant
            border.color: isSel ? Style.border : "transparent"
            border.width: 1

            Text {
              id: fTxt
              anchors.centerIn: parent
              text: modelData.label
              font.family: Style.fontText
              font.pixelSize: 10
              font.weight: isSel ? Font.Bold : Font.Medium
              color: isSel ? Style.textPrimary : Style.textMuted
            }

            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.holidayFilter = modelData.id }
          }
        }

        Item { Layout.fillWidth: true }

        // Sync Holidays Button
        Rectangle {
          Layout.preferredHeight: 22
          Layout.preferredWidth: syncTxt.implicitWidth + 14
          radius: 11
          color: syncHover.hovered
            ? Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, 0.24)
            : Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, 0.14)
          border.color: Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, 0.36)
          border.width: 1

          Text {
            id: syncTxt
            anchors.centerIn: parent
            text: (root.ipc && root.ipc.isSyncingHolidays) ? "Eşitleniyor..." : "↻ Eşitle"
            font.family: Style.fontText
            font.pixelSize: 9
            font.weight: Font.DemiBold
            color: Style.accentCyan
          }

          HoverHandler { id: syncHover; cursorShape: Qt.PointingHandCursor }
          TapHandler {
            onTapped: {
              if (root.ipc) root.ipc.syncHolidays(root.viewYear)
            }
          }
        }
      }

      // Upcoming Holidays Scrollable List
      ListView {
        id: holidaysList
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.upcomingHolidays

        delegate: Rectangle {
          id: holCard
          required property var modelData
          required property int index
          readonly property color hAccent: root.resolveHolidayColor(modelData)
          readonly property bool isNext: index === 0

          width: holidaysList.width
          height: 48
          radius: 12
          color: isNext
            ? Qt.rgba(hAccent.r, hAccent.g, hAccent.b, holHover.hovered ? 0.22 : 0.14)
            : (holHover.hovered ? Style.surfaceHover : Style.surfaceVariant)
          border.color: isNext
            ? Qt.rgba(hAccent.r, hAccent.g, hAccent.b, 0.42)
            : (holHover.hovered ? Style.borderHover : Style.borderSubtle)
          border.width: 1

          HoverHandler { id: holHover; cursorShape: Qt.PointingHandCursor }
          TapHandler {
            onTapped: root.jumpToDateRequested(modelData.date)
          }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 9
            spacing: 8

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 2

              Text {
                text: modelData.name
                font.family: Style.fontText
                font.pixelSize: 11
                font.weight: holCard.isNext ? Font.Bold : Font.DemiBold
                color: Style.textPrimary
                elide: Text.ElideRight
                Layout.fillWidth: true
              }

              Text {
                text: {
                  let dateLabel = Cal.formatTurkishFullDate(modelData.date)
                  let kind = modelData.is_half_day ? "Yarım Gün" : (modelData.type === "religious" ? "Dini" : "Milli")
                  return dateLabel + " · " + kind
                }
                font.family: Style.fontText
                font.pixelSize: 9
                font.weight: modelData.is_half_day ? Font.DemiBold : Font.Normal
                color: modelData.is_half_day ? Style.accentYellow : Style.textMuted
                elide: Text.ElideRight
                Layout.fillWidth: true
              }
            }

            // Countdown Badge
            Rectangle {
              Layout.preferredHeight: 22
              Layout.preferredWidth: Math.max(44, cdTxt.implicitWidth + 12)
              radius: 11
              color: holCard.isNext
                ? holCard.hAccent
                : Qt.rgba(holCard.hAccent.r, holCard.hAccent.g, holCard.hAccent.b, 0.16)

              Text {
                id: cdTxt
                anchors.centerIn: parent
                text: Cal.formatCountdownBadge(modelData.daysUntil)
                font.family: Style.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Bold
                font.features: ({ "tnum": 1 })
                color: holCard.isNext ? Cal.contrastTextOn(holCard.hAccent) : holCard.hAccent
              }
            }
          }
        }
      }
    }
  }
}
