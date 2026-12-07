import QtQuick
import QtQuick.Layouts
import ".."
import "../../.."

Item {
  id: root

  property var ipc

  property int newHour: 8
  property int newMinute: 0
  property string newAlarmLabel: "Alarm"
  property var selectedDays: [1, 2, 3, 4, 5] // Default: Hafta İçi
  property bool showAddPanel: false

  readonly property var alarmsList: (root.ipc && root.ipc.alarms) ? root.ipc.alarms : []

  // Combined model for 2×2 Bento Grid (all alarms + trailing "+ Yeni Alarm" Bento card)
  readonly property var gridCardsModel: {
    let out = []
    for (let i = 0; i < alarmsList.length; i++) {
      out.push({ "isAddCard": false, "alarm": alarmsList[i] })
    }
    out.push({ "isAddCard": true, "alarm": null })
    return out
  }

  readonly property var nextAlarmInfo: {
    let _tick = ClockManager.currentDateTime
    return ClockManager.findNextActiveAlarm(alarmsList, _tick)
  }

  function isDaySelected(dayNum) {
    return selectedDays.indexOf(dayNum) !== -1
  }

  function toggleDay(dayNum) {
    let copy = selectedDays.slice()
    let idx = copy.indexOf(dayNum)
    if (idx === -1) copy.push(dayNum)
    else copy.splice(idx, 1)
    copy.sort((a, b) => a - b)
    selectedDays = copy
  }

  function setPresetDays(type) {
    if (type === "WEEKDAYS") selectedDays = [1, 2, 3, 4, 5]
    else if (type === "EVERYDAY") selectedDays = [1, 2, 3, 4, 5, 6, 7]
    else if (type === "ONCE") selectedDays = []
  }

  function submitNewAlarm() {
    let h = Math.max(0, Math.min(23, root.newHour))
    let m = Math.max(0, Math.min(59, root.newMinute))
    let formatted = (h < 10 ? "0" + h : "" + h) + ":" + (m < 10 ? "0" + m : "" + m)
    let label = (sheetLabelInput ? sheetLabelInput.text.trim() : "") || root.newAlarmLabel.trim() || "Alarm"

    if (root.ipc) {
      root.ipc.addAlarm(formatted, label, root.selectedDays, "")
      root.ipc.sendAction("get_alarms", {})
    }

    root.showAddPanel = false
    root.newAlarmLabel = "Alarm"
  }

  // ===========================================================================
  // VIEW 1: 2×2 TACTILE BENTO ALARMS GRID + SUMMARY BAR
  // ===========================================================================
  ColumnLayout {
    anchors.fill: parent
    spacing: 10
    visible: !root.showAddPanel

    // Scrollable 2-Column Bento Card Grid
    GridView {
      id: alarmGrid
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      cellWidth: Math.floor((width + 10) / 2)
      cellHeight: 112
      model: root.gridCardsModel
      boundsBehavior: Flickable.StopAtBounds

      delegate: Item {
        required property var modelData
        width: alarmGrid.cellWidth
        height: alarmGrid.cellHeight

        // Inner card with 10px grid gutter
        Item {
          anchors.fill: parent
          anchors.rightMargin: 10
          anchors.bottomMargin: 10

          // -------------------------------------------------------------------
          // A. Regular Tactile Alarm Bento Tile
          // -------------------------------------------------------------------
          Rectangle {
            id: alarmCard
            visible: !modelData.isAddCard
            anchors.fill: parent
            radius: 16
            readonly property var al: modelData.alarm
            readonly property bool isOn: !!(al && al.enabled)
            readonly property string countdownStr: {
              let _tick = ClockManager.currentDateTime
              if (!isOn) return "Kapalı"
              let mins = ClockManager.minutesUntilAlarm(al, _tick)
              return mins >= 0 ? ClockManager.formatCountdownMinutes(mins) : ""
            }

            color: alarmCard.isOn
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, tileHover.hovered ? 0.22 : 0.14)
              : (tileHover.hovered ? Style.surfaceHover : Style.surface)
            border.color: alarmCard.isOn
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.36)
              : Style.borderSubtle
            border.width: 1

            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            HoverHandler { id: tileHover }

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: 12
              spacing: 2

              // Top Row: Big Time + iOS Toggle Switch
              RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 6

                Text {
                  text: alarmCard.al ? (alarmCard.al.time || "00:00") : "00:00"
                  color: alarmCard.isOn ? Style.textPrimary : Style.textMuted
                  font.family: Style.fontDisplay
                  font.pixelSize: 25
                  font.weight: Font.Bold
                  font.letterSpacing: -0.6
                  font.features: ({ "tnum": 1 })
                  Layout.fillWidth: true
                }

                // iOS Theme-Reactive Toggle Switch
                Rectangle {
                  width: 36
                  height: 20
                  radius: 10
                  color: alarmCard.isOn ? Style.accent : Style.surfaceVariant
                  Layout.alignment: Qt.AlignVCenter

                  Behavior on color { ColorAnimation { duration: 160 } }

                  Rectangle {
                    width: 15
                    height: 15
                    radius: 7.5
                    color: alarmCard.isOn ? ClockManager.contrastTextOn(Style.accent) : Style.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                    x: alarmCard.isOn ? parent.width - width - 2.5 : 2.5

                    Behavior on x {
                      SpringAnimation { spring: 32; damping: 0.8 }
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (root.ipc && alarmCard.al) {
                        root.ipc.toggleAlarm(alarmCard.al.id, !alarmCard.al.enabled)
                      }
                    }
                  }
                }
              }

              // Label
              Text {
                text: alarmCard.al ? (alarmCard.al.label || "Alarm") : "Alarm"
                color: alarmCard.isOn ? Style.textPrimary : Style.textSecondary
                font.family: Style.fontText
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: true
              }

              // Repeat Days Summary
              Text {
                text: alarmCard.al ? ClockManager.formatDaysSummary(alarmCard.al.days) : ""
                color: alarmCard.isOn ? Style.accent : Style.textMuted
                font.family: Style.fontText
                font.pixelSize: 10
                font.weight: Font.Medium
                elide: Text.ElideRight
                Layout.fillWidth: true
              }

              Item { Layout.fillHeight: true }

              // Bottom Row: Countdown + Subtle Hover Delete Button
              RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 4

                Text {
                  text: alarmCard.countdownStr
                  color: Style.textMuted
                  font.family: Style.fontText
                  font.pixelSize: 10
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Rectangle {
                  width: 20
                  height: 20
                  radius: 10
                  opacity: (tileHover.hovered || delHover.hovered) ? 1.0 : 0.25
                  color: delHover.hovered ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.22) : "transparent"

                  Behavior on opacity { NumberAnimation { duration: 120 } }

                  Text {
                    anchors.centerIn: parent
                    text: "✕"
                    color: delHover.hovered ? Style.accentRed : Style.textMuted
                    font.pixelSize: 10
                  }

                  HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
                  TapHandler {
                    onTapped: {
                      if (root.ipc && alarmCard.al) {
                        root.ipc.deleteAlarm(alarmCard.al.id)
                      }
                    }
                  }
                }
              }
            }
          }

          // -------------------------------------------------------------------
          // B. Quick Add Bento Tile (Trailing Grid Card)
          // -------------------------------------------------------------------
          Rectangle {
            visible: modelData.isAddCard
            anchors.fill: parent
            radius: 16
            color: addCardHover.hovered ? Style.surfaceHover : Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.035)
            border.color: addCardHover.hovered ? Style.borderHover : Style.border
            border.width: 1

            Behavior on color { ColorAnimation { duration: 130 } }
            Behavior on border.color { ColorAnimation { duration: 130 } }

            Column {
              anchors.centerIn: parent
              spacing: 6

              Rectangle {
                width: 34
                height: 34
                radius: 17
                anchors.horizontalCenter: parent.horizontalCenter
                color: addCardHover.hovered
                  ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
                  : Style.surfaceVariant

                Text {
                  anchors.centerIn: parent
                  text: "+"
                  color: addCardHover.hovered ? Style.accent : Style.textPrimary
                  font.pixelSize: 20
                  font.weight: Font.Normal
                }
              }

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Yeni Alarm"
                color: addCardHover.hovered ? Style.textPrimary : Style.textSecondary
                font.family: Style.fontText
                font.pixelSize: 11
                font.weight: Font.DemiBold
              }
            }

            HoverHandler { id: addCardHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.showAddPanel = true }
          }
        }
      }
    }

    // Bottom Summary Dock Bar
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 38
      radius: 13
      color: Style.surface
      border.color: Style.borderSubtle
      border.width: 1

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 8
        spacing: 8

        Rectangle {
          width: 7
          height: 7
          radius: 3.5
          color: (root.nextAlarmInfo && root.nextAlarmInfo.activeCount > 0) ? Style.accent : Style.textMuted
        }

        Text {
          Layout.fillWidth: true
          text: {
            if (root.nextAlarmInfo && root.nextAlarmInfo.alarm) {
              return root.nextAlarmInfo.activeCount + " aktif alarm · Sıradaki " + root.nextAlarmInfo.alarm.time + " (" + root.nextAlarmInfo.countdown + ")"
            }
            if (root.alarmsList.length > 0) {
              return root.alarmsList.length + " kayıtlı alarm · Aktif alarm yok"
            }
            return "Kayıtlı alarm yok · Yeni alarm kurabilirsiniz"
          }
          color: Style.textSecondary
          font.family: Style.fontText
          font.pixelSize: 11
          elide: Text.ElideRight
        }

        Rectangle {
          implicitWidth: quickAddTxt.implicitWidth + 18
          implicitHeight: 24
          radius: 8
          color: quickAddH.hovered ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.28) : Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)

          Text {
            id: quickAddTxt
            anchors.centerIn: parent
            text: "+ Yeni"
            color: Style.accent
            font.family: Style.fontText
            font.pixelSize: 11
            font.weight: Font.Bold
          }

          HoverHandler { id: quickAddH; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.showAddPanel = true }
        }
      }
    }
  }

  // ===========================================================================
  // VIEW 2: ADD ALARM BENTO CONFIGURATION SHEET
  // ===========================================================================
  Rectangle {
    anchors.fill: parent
    radius: 16
    color: Style.surface
    border.color: Style.borderSubtle
    border.width: 1
    visible: root.showAddPanel

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 12
      spacing: 7

      // Header
      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Text {
          text: "Yeni Alarm Kur"
          color: Style.textPrimary
          font.family: Style.fontDisplay
          font.pixelSize: 13
          font.weight: Font.DemiBold
        }

        Item { Layout.fillWidth: true }

        Rectangle {
          width: 22
          height: 22
          radius: 11
          color: closeTopHover.hovered ? Style.surfaceHover : Style.surfaceVariant

          Text {
            anchors.centerIn: parent
            text: "✕"
            color: Style.textSecondary
            font.pixelSize: 10
          }

          HoverHandler { id: closeTopHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.showAddPanel = false }
        }
      }

      // TimePicker Control
      TimePicker {
        id: alarmTimePicker
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 196
        Layout.preferredHeight: 60
        hour: root.newHour
        minute: root.newMinute
        onTimeChanged: (h, m, str) => {
          root.newHour = h
          root.newMinute = m
        }
      }

      // Editable Label Input Box
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: 9
        color: Style.surfaceVariant
        border.color: sheetLabelInput.activeFocus ? Style.accent : Style.borderSubtle
        border.width: 1

        TextInput {
          id: sheetLabelInput
          anchors.fill: parent
          anchors.leftMargin: 10
          anchors.rightMargin: 10
          verticalAlignment: TextInput.AlignVCenter
          text: root.newAlarmLabel
          color: Style.textPrimary
          font.family: Style.fontText
          font.pixelSize: 12
          selectByMouse: true
          onTextChanged: root.newAlarmLabel = text

          Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            text: "Alarm etiketi..."
            color: Style.textMuted
            font.family: Style.fontText
            font.pixelSize: 12
            visible: !sheetLabelInput.text && !sheetLabelInput.activeFocus
          }
        }
      }

      // Repeat Presets Row
      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 24
        spacing: 6

        Repeater {
          model: [
            { "id": "WEEKDAYS", "label": "Hafta İçi", "active": root.selectedDays.length === 5 && root.selectedDays[0] === 1 && root.selectedDays[4] === 5 },
            { "id": "EVERYDAY", "label": "Her Gün", "active": root.selectedDays.length === 7 },
            { "id": "ONCE", "label": "Tek Sefer", "active": root.selectedDays.length === 0 }
          ]

          delegate: Rectangle {
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            radius: 8
            color: modelData.active
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
              : Style.surfaceVariant
            border.color: modelData.active
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.45)
              : "transparent"
            border.width: 1

            Text {
              anchors.centerIn: parent
              text: modelData.label
              color: modelData.active ? Style.accent : Style.textSecondary
              font.family: Style.fontText
              font.pixelSize: 10
              font.weight: modelData.active ? Font.Bold : Font.Medium
            }

            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.setPresetDays(modelData.id) }
          }
        }
      }

      // Individual Day Toggle Pills
      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 24
        spacing: 4

        Repeater {
          model: [
            { "num": 1, "label": "Pt" },
            { "num": 2, "label": "Sa" },
            { "num": 3, "label": "Ça" },
            { "num": 4, "label": "Pe" },
            { "num": 5, "label": "Cu" },
            { "num": 6, "label": "Ct" },
            { "num": 7, "label": "Pz" }
          ]

          delegate: Rectangle {
            required property var modelData
            readonly property bool isSel: root.isDaySelected(modelData.num)

            Layout.fillWidth: true
            Layout.preferredHeight: 24
            radius: 7
            color: isSel ? Style.accent : Style.surfaceVariant

            Text {
              anchors.centerIn: parent
              text: modelData.label
              color: isSel ? ClockManager.contrastTextOn(Style.accent) : Style.textSecondary
              font.family: Style.fontText
              font.pixelSize: 10
              font.weight: isSel ? Font.Bold : Font.Medium
            }

            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.toggleDay(modelData.num) }
          }
        }
      }

      Item { Layout.fillHeight: true }

      // Bottom Cancel / Save Buttons
      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 34
        spacing: 8

        Rectangle {
          Layout.preferredWidth: 96
          Layout.fillHeight: true
          radius: 10
          color: cancelHover.hovered ? Style.surfaceHover : Style.surfaceVariant
          border.color: Style.borderSubtle
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: "İptal"
            color: Style.textSecondary
            font.family: Style.fontText
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.showAddPanel = false }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: 10
          color: saveHover.hovered ? Style.accentHover : Style.accent

          Text {
            anchors.centerIn: parent
            text: "Alarmı Kaydet"
            color: ClockManager.contrastTextOn(Style.accent)
            font.family: Style.fontText
            font.pixelSize: 12
            font.weight: Font.Bold
          }

          HoverHandler { id: saveHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.submitNewAlarm() }
        }
      }
    }
  }
}
