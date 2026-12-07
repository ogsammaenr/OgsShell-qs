import QtQuick
import QtQuick.Layouts
import "../../.."

Item {
  id: root

  property var ipc
  property bool showConfigPanel: false

  signal navigateToTab(string tabName)

  // Reactive Next Active Alarm summary (re-evaluates every second & on IPC alarm updates)
  readonly property var nextAlarmInfo: {
    let _tick = ClockManager.currentDateTime
    let list = (root.ipc && root.ipc.alarms) ? root.ipc.alarms : []
    return ClockManager.findNextActiveAlarm(list, _tick)
  }

  readonly property color pomoAccent: ClockManager.pomodoroPhase === "work" ? Style.accentSecondary : Style.accentCyan

  // ===========================================================================
  // VIEW 1: BENTO COCKPIT DASHBOARD
  // ===========================================================================
  ColumnLayout {
    anchors.fill: parent
    spacing: 10
    visible: !root.showConfigPanel

    // -------------------------------------------------------------------------
    // ROW 1: Hero Clock Tile (Left) + Live World Clocks Stack Tile (Right)
    // -------------------------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 164
      spacing: 10

      // Left: Hero Local Clock Bento Card
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 16
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        clip: true

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 14
          spacing: 0

          // Top Row: Location Pill + Settings Gear Button
          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 24
            spacing: 8

            Rectangle {
              implicitWidth: locPillText.implicitWidth + 18
              implicitHeight: 22
              radius: 11
              color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)
              border.color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.30)
              border.width: 1

              Text {
                id: locPillText
                anchors.centerIn: parent
                text: ClockManager.selectedCity + " · " + ClockManager.currentUtcOffsetStr
                font.family: Style.fontText
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Style.accent
              }
            }

            Item { Layout.fillWidth: true }

            // Settings Trigger Button
            Rectangle {
              Layout.preferredWidth: 26
              Layout.preferredHeight: 22
              radius: 8
              color: gearHover.hovered ? Style.surfaceHover : Style.surfaceVariant
              border.color: gearHover.hovered ? Style.borderHover : Style.borderSubtle
              border.width: 1

              Behavior on color { ColorAnimation { duration: 120 } }

              Text {
                anchors.centerIn: parent
                text: "󰒓"
                font.pixelSize: 12
                color: gearHover.hovered ? Style.accent : Style.textSecondary
              }

              HoverHandler { id: gearHover; cursorShape: Qt.PointingHandCursor }
              TapHandler { onTapped: root.showConfigPanel = true }
            }
          }

          Item { Layout.fillHeight: true }

          // Giant Tabular Time Display
          Item {
            id: heroTimeRow
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(46, mainTimeText.implicitHeight)

            Text {
              id: mainTimeText
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: ClockManager.currentDisplayTime
              color: Style.textPrimary
              font.family: Style.fontDisplay
              font.pixelSize: ClockManager.is24HourFormat ? 48 : 36
              font.weight: Font.Bold
              font.letterSpacing: -1.2
              font.features: ({ "tnum": 1 })
            }

            Text {
              visible: ClockManager.showSeconds
              anchors.left: mainTimeText.right
              anchors.leftMargin: 4
              anchors.baseline: mainTimeText.baseline
              text: ":" + ClockManager.currentDisplaySeconds
              color: Style.accent
              font.family: Style.fontDisplay
              font.pixelSize: 22
              font.weight: Font.DemiBold
              font.features: ({ "tnum": 1 })
            }
          }

          Item { Layout.preferredHeight: 6 }

          // Full Date
          Text {
            text: ClockManager.currentFullDate
            color: Style.textSecondary
            font.family: Style.fontText
            font.pixelSize: 12
            font.weight: Font.Medium
            elide: Text.ElideRight
            Layout.fillWidth: true
          }

          Item { Layout.preferredHeight: 10 }

          // Live Day Progress Bar (00:00 -> 24:00)
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            radius: 2
            color: Style.surfaceVariant

            Rectangle {
              height: parent.height
              width: Math.max(4, parent.width * ClockManager.currentDayProgress)
              radius: 2
              color: Style.accent
              opacity: 0.85

              Behavior on width {
                NumberAnimation { duration: 300; easing.type: Easing.OutQuad }
              }
            }
          }
        }
      }

      // Right: Live World Clocks Bento Stack Tile
      Rectangle {
        Layout.preferredWidth: 192
        Layout.fillHeight: true
        radius: 16
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        clip: true

        ColumnLayout {
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 12
          anchors.topMargin: 11
          anchors.bottomMargin: 10
          spacing: 4

          Text {
            text: "DÜNYA SAATLERİ"
            color: Style.textMuted
            font.family: Style.fontText
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.9
          }

          Repeater {
            model: ClockManager.secondaryWorldClocks

            delegate: Item {
              required property var modelData
              required property int index

              Layout.fillWidth: true
              Layout.fillHeight: true

              Rectangle {
                anchors.fill: parent
                anchors.leftMargin: -6
                anchors.rightMargin: -6
                radius: 9
                color: cityHover.hovered ? Style.surfaceHover : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
              }

              RowLayout {
                anchors.fill: parent
                spacing: 6

                Column {
                  Layout.fillWidth: true
                  Layout.alignment: Qt.AlignVCenter
                  spacing: 1

                  Row {
                    spacing: 5
                    Rectangle {
                      width: 6
                      height: 6
                      radius: 3
                      anchors.verticalCenter: parent.verticalCenter
                      color: modelData.isDay ? Style.accent : Style.accentSecondary
                    }
                    Text {
                      text: modelData.city
                      color: Style.textPrimary
                      font.family: Style.fontText
                      font.pixelSize: 12
                      font.weight: Font.DemiBold
                    }
                  }

                  Text {
                    text: modelData.metaStr
                    color: Style.textMuted
                    font.family: Style.fontText
                    font.pixelSize: 9
                    leftPadding: 11
                  }
                }

                Text {
                  text: modelData.timeStr
                  color: Style.textPrimary
                  font.family: Style.fontDisplay
                  font.pixelSize: ClockManager.is24HourFormat ? 15 : 12
                  font.weight: Font.Bold
                  font.features: ({ "tnum": 1 })
                  Layout.alignment: Qt.AlignVCenter
                }
              }

              // Subtle hairline divider between cities
              Rectangle {
                visible: index < 2
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Style.borderSubtle
              }

              HoverHandler { id: cityHover; cursorShape: Qt.PointingHandCursor }
              TapHandler {
                onTapped: ClockManager.setLocation(modelData.city, modelData.country, modelData.offset)
              }
            }
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // ROW 2: Next Alarm Tile (Bottom Left) + Quick Pomodoro Tile (Bottom Right)
    // -------------------------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 94
      Layout.maximumHeight: 94
      spacing: 10

      // Bottom Left: Next Alarm Bento Tile
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 16
        color: alarmTileHover.hovered ? Style.surfaceHover : Style.surface
        border.color: (root.nextAlarmInfo && root.nextAlarmInfo.alarm)
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.25)
          : Style.borderSubtle
        border.width: 1

        Behavior on color { ColorAnimation { duration: 130 } }

        HoverHandler { id: alarmTileHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.navigateToTab("ALARMS") }

        RowLayout {
          anchors.fill: parent
          anchors.margins: 13
          spacing: 8

          ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Text {
              text: "SIRADAKİ ALARM"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }

            Text {
              text: (root.nextAlarmInfo && root.nextAlarmInfo.alarm) ? root.nextAlarmInfo.alarm.time : "Kapalı"
              color: (root.nextAlarmInfo && root.nextAlarmInfo.alarm) ? Style.textPrimary : Style.textMuted
              font.family: Style.fontDisplay
              font.pixelSize: 25
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
            }

            Text {
              text: (root.nextAlarmInfo && root.nextAlarmInfo.alarm)
                ? (ClockManager.formatDaysSummary(root.nextAlarmInfo.alarm.days) + " · " + root.nextAlarmInfo.countdown)
                : "Yeni alarm kurmak için tıkla"
              color: (root.nextAlarmInfo && root.nextAlarmInfo.alarm) ? Style.accent : Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 10
              font.weight: Font.Medium
              elide: Text.ElideRight
              Layout.fillWidth: true
            }
          }

          // Quick Toggle for Next Alarm (or + badge when none active)
          Rectangle {
            visible: !!(root.nextAlarmInfo && root.nextAlarmInfo.alarm)
            width: 38
            height: 22
            radius: 11
            Layout.alignment: Qt.AlignVCenter
            color: Style.accent
            z: 5

            Rectangle {
              width: 16
              height: 16
              radius: 8
              anchors.verticalCenter: parent.verticalCenter
              x: parent.width - width - 3
              color: ClockManager.contrastTextOn(Style.accent)
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                mouse.accepted = true
                if (root.ipc && root.nextAlarmInfo && root.nextAlarmInfo.alarm) {
                  root.ipc.toggleAlarm(root.nextAlarmInfo.alarm.id, false)
                }
              }
            }
          }

          Rectangle {
            visible: !(root.nextAlarmInfo && root.nextAlarmInfo.alarm)
            width: 32
            height: 32
            radius: 16
            Layout.alignment: Qt.AlignVCenter
            color: Style.surfaceVariant
            border.color: Style.borderSubtle
            border.width: 1

            Text {
              anchors.centerIn: parent
              text: "+"
              color: Style.textSecondary
              font.pixelSize: 16
              font.weight: Font.Medium
            }
          }
        }
      }

      // Bottom Right: Quick Pomodoro Bento Tile (Theme Warm Accent Tinted)
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 16
        color: Qt.rgba(root.pomoAccent.r, root.pomoAccent.g, root.pomoAccent.b, pomoTileHover.hovered ? 0.22 : 0.14)
        border.color: Qt.rgba(root.pomoAccent.r, root.pomoAccent.g, root.pomoAccent.b, ClockManager.pomodoroRunning ? 0.55 : 0.30)
        border.width: 1

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        HoverHandler { id: pomoTileHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.navigateToTab("POMODORO") }

        RowLayout {
          anchors.fill: parent
          anchors.margins: 13
          spacing: 8

          ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Text {
              text: ClockManager.pomodoroRunning
                ? (ClockManager.pomodoroPhase === "work" ? "ODAKLANMA · AKTİF" : "MOLA · AKTİF")
                : "HIZLI ODAK · POMODORO"
              color: root.pomoAccent
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }

            Text {
              text: ClockManager.pomodoroFormattedTime
              color: Style.textPrimary
              font.family: Style.fontDisplay
              font.pixelSize: 25
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
            }

            Text {
              text: "Seans " + ClockManager.pomodoroCompletedSessions + "/" + ClockManager.pomodoroTargetSessions + (ClockManager.pomodoroRunning ? " · Çalışıyor" : " · Tek tık başlat")
              color: Style.textSecondary
              font.family: Style.fontText
              font.pixelSize: 10
              elide: Text.ElideRight
              Layout.fillWidth: true
            }
          }

          // Tactile Play / Pause Circle Button
          Rectangle {
            width: 38
            height: 38
            radius: 19
            Layout.alignment: Qt.AlignVCenter
            color: playBtnMouse.containsMouse ? Qt.lighter(root.pomoAccent, 1.1) : root.pomoAccent
            z: 5

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
              anchors.centerIn: parent
              text: ClockManager.pomodoroRunning ? "󰏤" : "󰐊"
              font.pixelSize: 18
              color: ClockManager.contrastTextOn(root.pomoAccent)
            }

            MouseArea {
              id: playBtnMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                mouse.accepted = true
                ClockManager.togglePomodoro()
              }
            }
          }
        }
      }
    }
  }

  // ===========================================================================
  // VIEW 2: LOCATION & CLOCK SETTINGS BENTO SHEET
  // ===========================================================================
  Rectangle {
    anchors.fill: parent
    radius: 16
    color: Style.surface
    border.color: Style.borderSubtle
    border.width: 1
    visible: root.showConfigPanel

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 14
      spacing: 10

      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Text {
          text: "Konum ve Saat Biçimi"
          color: Style.textPrimary
          font.family: Style.fontDisplay
          font.pixelSize: 13
          font.weight: Font.DemiBold
        }
        Item { Layout.fillWidth: true }
        Text {
          text: ClockManager.selectedCity + " · " + ClockManager.currentUtcOffsetStr
          color: Style.accent
          font.family: Style.fontText
          font.pixelSize: 11
          font.weight: Font.Medium
        }
      }

      // 3×2 Bento City Preset Grid
      GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 3
        rowSpacing: 8
        columnSpacing: 8

        Repeater {
          model: ClockManager.worldCitiesCatalog

          delegate: Rectangle {
            required property var modelData
            readonly property bool isSel: ClockManager.selectedCity === modelData.city

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: isSel
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.18)
              : (presetHover.hovered ? Style.surfaceHover : Style.surfaceVariant)
            border.color: isSel ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.5) : Style.borderSubtle
            border.width: 1

            Behavior on color { ColorAnimation { duration: 120 } }

            Column {
              anchors.centerIn: parent
              spacing: 2

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: modelData.city
                color: isSel ? Style.accent : Style.textPrimary
                font.family: Style.fontText
                font.pixelSize: 12
                font.weight: isSel ? Font.Bold : Font.Medium
              }

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "UTC" + (modelData.offset >= 0 ? "+" + modelData.offset : modelData.offset)
                color: Style.textMuted
                font.family: Style.fontText
                font.pixelSize: 10
              }
            }

            HoverHandler { id: presetHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
              onTapped: ClockManager.setLocation(modelData.city, modelData.country, modelData.offset)
            }
          }
        }
      }

      // Format Toggles + Done Button Row
      RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 36
        spacing: 8

        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: 11
          color: fmtHover.hovered ? Style.surfaceHover : Style.surfaceVariant
          border.color: Style.borderSubtle
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: ClockManager.is24HourFormat ? "24-Saat Formatı" : "12-Saat (AM/PM)"
            color: Style.textPrimary
            font.family: Style.fontText
            font.pixelSize: 11
            font.weight: Font.Medium
          }

          HoverHandler { id: fmtHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: ClockManager.is24HourFormat = !ClockManager.is24HourFormat }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: 11
          color: secHover.hovered ? Style.surfaceHover : Style.surfaceVariant
          border.color: Style.borderSubtle
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: ClockManager.showSeconds ? "Saniye: Açık" : "Saniye: Kapalı"
            color: Style.textPrimary
            font.family: Style.fontText
            font.pixelSize: 11
            font.weight: Font.Medium
          }

          HoverHandler { id: secHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: ClockManager.showSeconds = !ClockManager.showSeconds }
        }

        Rectangle {
          Layout.preferredWidth: 104
          Layout.fillHeight: true
          radius: 11
          color: doneHover.hovered ? Style.accentHover : Style.accent

          Text {
            anchors.centerIn: parent
            text: "Tamam"
            color: ClockManager.contrastTextOn(Style.accent)
            font.family: Style.fontText
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }

          HoverHandler { id: doneHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: root.showConfigPanel = false }
        }
      }
    }
  }
}
