import QtQuick
import QtQuick.Layouts
import "../../.."

Item {
  id: root

  property bool showSettingsView: false

  readonly property color phaseAccent: ClockManager.pomodoroPhase === "work" ? Style.accent : Style.accentSecondary
  readonly property int progressPercent: Math.round(ClockManager.pomodoroProgress * 100)
  readonly property bool goalReached: ClockManager.pomodoroCompletedSessions >= ClockManager.pomodoroTargetSessions

  readonly property var quickPresets: [
    { "label": "25 / 5", "w": 25, "b": 5 },
    { "label": "50 / 10", "w": 50, "b": 10 },
    { "label": "15 / 3", "w": 15, "b": 3 }
  ]

  // ===========================================================================
  // VIEW 1: BENTO COCKPIT POMODORO TIMER
  // ===========================================================================
  ColumnLayout {
    anchors.fill: parent
    spacing: 10
    visible: !root.showSettingsView

    // -------------------------------------------------------------------------
    // TOP HERO BENTO CARD: Circular Ring (Left) + Countdown & Phase (Right)
    // -------------------------------------------------------------------------
    Rectangle {
      Layout.fillWidth: true
      Layout.fillHeight: true
      radius: 16
      color: Style.surface
      border.color: ClockManager.pomodoroRunning
        ? Qt.rgba(root.phaseAccent.r, root.phaseAccent.g, root.phaseAccent.b, 0.36)
        : Style.borderSubtle
      border.width: 1

      Behavior on border.color { ColorAnimation { duration: 180 } }

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 22

        // Left: Smooth Theme-Reactive Circular Progress Ring
        Item {
          Layout.preferredWidth: 96
          Layout.preferredHeight: 96
          Layout.alignment: Qt.AlignVCenter

          Canvas {
            id: ringCanvas
            anchors.fill: parent

            property real animProgress: ClockManager.pomodoroProgress
            property color ringColor: root.phaseAccent
            property color trackColor: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.10)

            Behavior on animProgress {
              NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            onAnimProgressChanged: requestPaint()
            onRingColorChanged: requestPaint()
            onTrackColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
              let ctx = getContext("2d")
              ctx.clearRect(0, 0, width, height)

              let cx = width / 2
              let cy = height / 2
              let r = Math.min(cx, cy) - 6
              let lw = 7

              // Background Track
              ctx.beginPath()
              ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
              ctx.lineWidth = lw
              ctx.strokeStyle = trackColor
              ctx.stroke()

              // Active Progress Arc
              let pct = Math.max(0.0, Math.min(1.0, animProgress))
              if (pct > 0.002) {
                let startAngle = -Math.PI / 2
                let endAngle = startAngle + (Math.PI * 2 * pct)
                ctx.beginPath()
                ctx.arc(cx, cy, r, startAngle, endAngle, false)
                ctx.lineWidth = lw
                ctx.lineCap = "round"
                ctx.strokeStyle = ringColor
                ctx.stroke()
              }
            }
          }

          Column {
            anchors.centerIn: parent
            spacing: 0

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: root.progressPercent + "%"
              color: Style.textPrimary
              font.family: Style.fontDisplay
              font.pixelSize: 17
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
            }

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: ClockManager.pomodoroRunning ? "aktif" : "hazır"
              color: ClockManager.pomodoroRunning ? root.phaseAccent : Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Medium
            }
          }
        }

        // Right: Phase Switcher + Giant Tabular Countdown + Next Subtitle
        ColumnLayout {
          Layout.fillWidth: true
          Layout.alignment: Qt.AlignVCenter
          spacing: 4

          // Phase Capsule Switcher (Çalışma / Mola)
          Row {
            spacing: 6

            Rectangle {
              implicitWidth: workLbl.implicitWidth + 16
              implicitHeight: 22
              radius: 11
              color: ClockManager.pomodoroPhase === "work"
                ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
                : Style.surfaceVariant
              border.color: ClockManager.pomodoroPhase === "work"
                ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.48)
                : "transparent"
              border.width: 1

              Text {
                id: workLbl
                anchors.centerIn: parent
                text: "ODAKLANMA"
                color: ClockManager.pomodoroPhase === "work" ? Style.accent : Style.textMuted
                font.family: Style.fontText
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.6
              }

              HoverHandler { cursorShape: Qt.PointingHandCursor }
              TapHandler { onTapped: ClockManager.setPomodoroPhase("work") }
            }

            Rectangle {
              implicitWidth: breakLbl.implicitWidth + 16
              implicitHeight: 22
              radius: 11
              color: ClockManager.pomodoroPhase === "break"
                ? Qt.rgba(Style.accentSecondary.r, Style.accentSecondary.g, Style.accentSecondary.b, 0.22)
                : Style.surfaceVariant
              border.color: ClockManager.pomodoroPhase === "break"
                ? Qt.rgba(Style.accentSecondary.r, Style.accentSecondary.g, Style.accentSecondary.b, 0.48)
                : "transparent"
              border.width: 1

              Text {
                id: breakLbl
                anchors.centerIn: parent
                text: "MOLA"
                color: ClockManager.pomodoroPhase === "break" ? Style.accentSecondary : Style.textMuted
                font.family: Style.fontText
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.6
              }

              HoverHandler { cursorShape: Qt.PointingHandCursor }
              TapHandler { onTapped: ClockManager.setPomodoroPhase("break") }
            }
          }

          // Hero Tabular Countdown
          Text {
            text: ClockManager.pomodoroFormattedTime
            color: Style.textPrimary
            font.family: Style.fontDisplay
            font.pixelSize: 44
            font.weight: Font.Bold
            font.letterSpacing: -1.2
            font.features: ({ "tnum": 1 })
          }

          // Contextual Subtitle
          Text {
            text: {
              if (ClockManager.pomodoroRunning) {
                return ClockManager.pomodoroPhase === "work"
                  ? ("Sonraki: " + ClockManager.pomodoroBreakMinutes + " dk Mola")
                  : ("Sonraki: " + ClockManager.pomodoroWorkMinutes + " dk Odaklanma")
              }
              if (ClockManager.pomodoroRemainingSec < ClockManager.pomodoroTotalSec && ClockManager.pomodoroRemainingSec > 0) {
                return "Duraklatıldı · Devam etmeye hazır"
              }
              return ClockManager.pomodoroPhase === "work"
                ? (ClockManager.pomodoroWorkMinutes + " dk çalışma · " + ClockManager.pomodoroBreakMinutes + " dk mola")
                : (ClockManager.pomodoroBreakMinutes + " dk dinlenme seansı")
            }
            color: Style.textSecondary
            font.family: Style.fontText
            font.pixelSize: 11
            elide: Text.ElideRight
            Layout.fillWidth: true
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // MIDDLE SPLIT BENTO ROW: Quick Presets (Left) + Daily Target Stack (Right)
    // -------------------------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 90
      Layout.maximumHeight: 90
      spacing: 10

      // Left Tile: Quick Presets + Custom Settings Link
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 15
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 12
          spacing: 6

          Text {
            text: "HAZIR ŞABLON"
            color: Style.textMuted
            font.family: Style.fontText
            font.pixelSize: 9
            font.weight: Font.Bold
            font.letterSpacing: 0.8
          }

          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: 6

            Repeater {
              model: root.quickPresets

              delegate: Rectangle {
                required property var modelData
                readonly property bool isSel: ClockManager.pomodoroWorkMinutes === modelData.w && ClockManager.pomodoroBreakMinutes === modelData.b

                Layout.fillWidth: true
                Layout.preferredHeight: 26
                radius: 8
                color: isSel
                  ? Qt.rgba(root.phaseAccent.r, root.phaseAccent.g, root.phaseAccent.b, 0.22)
                  : (pHover.hovered ? Style.surfaceHover : Style.surfaceVariant)
                border.color: isSel
                  ? Qt.rgba(root.phaseAccent.r, root.phaseAccent.g, root.phaseAccent.b, 0.48)
                  : "transparent"
                border.width: 1

                Text {
                  anchors.centerIn: parent
                  text: modelData.label
                  color: isSel ? root.phaseAccent : Style.textSecondary
                  font.family: Style.fontText
                  font.pixelSize: 11
                  font.weight: isSel ? Font.Bold : Font.Medium
                }

                HoverHandler { id: pHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                  onTapped: ClockManager.applyPomodoroPreset(modelData.w, modelData.b)
                }
              }
            }
          }

          Text {
            text: "Özel süre ve hedef ayarla →"
            color: customHover.hovered ? Style.accent : Style.textMuted
            font.family: Style.fontText
            font.pixelSize: 10
            font.weight: Font.Medium

            HoverHandler { id: customHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.showSettingsView = true }
          }
        }
      }

      // Right Tile: Daily Target Session Stack
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 15
        color: Style.surface
        border.color: root.goalReached
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.45)
          : Style.borderSubtle
        border.width: 1

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 12
          spacing: 6

          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Text {
              text: "GÜNLÜK HEDEF"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }
            Item { Layout.fillWidth: true }
            Text {
              visible: root.goalReached
              text: "Tamamlandı"
              color: Style.accent
              font.family: Style.fontText
              font.pixelSize: 10
              font.weight: Font.Bold
            }
          }

          Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(24, sessionCountText.implicitHeight)

            Text {
              id: sessionCountText
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: ClockManager.pomodoroCompletedSessions + " / " + ClockManager.pomodoroTargetSessions
              color: root.goalReached ? Style.accent : Style.textPrimary
              font.family: Style.fontDisplay
              font.pixelSize: 20
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
            }
            Text {
              anchors.left: sessionCountText.right
              anchors.leftMargin: 5
              anchors.baseline: sessionCountText.baseline
              text: "seans"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 11
            }
          }

          // Horizontal Capsule Slots
          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 8
            spacing: 4

            Repeater {
              model: ClockManager.pomodoroTargetSessions

              delegate: Rectangle {
                required property int index
                readonly property bool isFilled: index < ClockManager.pomodoroCompletedSessions
                readonly property bool isCurrent: index === ClockManager.pomodoroCompletedSessions && ClockManager.pomodoroRunning && ClockManager.pomodoroPhase === "work"

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 4
                color: isFilled
                  ? Style.accent
                  : (isCurrent
                    ? Qt.rgba(Style.accentSecondary.r, Style.accentSecondary.g, Style.accentSecondary.b, 0.45)
                    : Style.surfaceVariant)
                border.color: isCurrent ? Style.accentSecondary : "transparent"
                border.width: isCurrent ? 1 : 0

                Behavior on color { ColorAnimation { duration: 200 } }
              }
            }
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // BOTTOM ACTION DOCK
    // -------------------------------------------------------------------------
    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 38
      Layout.maximumHeight: 38
      spacing: 10

      Rectangle {
        Layout.preferredWidth: 118
        Layout.fillHeight: true
        radius: 13
        color: resetHover.hovered ? Style.surfaceHover : Style.surface
        border.color: Style.borderSubtle
        border.width: 1

        Text {
          anchors.centerIn: parent
          text: "Sıfırla"
          color: Style.textSecondary
          font.family: Style.fontText
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }

        HoverHandler { id: resetHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: ClockManager.resetPomodoro() }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 13
        color: ClockManager.pomodoroRunning
          ? Qt.rgba(root.phaseAccent.r, root.phaseAccent.g, root.phaseAccent.b, playHover.hovered ? 0.30 : 0.22)
          : (playHover.hovered ? Qt.lighter(root.phaseAccent, 1.08) : root.phaseAccent)
        border.color: ClockManager.pomodoroRunning
          ? Qt.rgba(root.phaseAccent.r, root.phaseAccent.g, root.phaseAccent.b, 0.50)
          : "transparent"
        border.width: ClockManager.pomodoroRunning ? 1 : 0

        Behavior on color { ColorAnimation { duration: 130 } }

        Text {
          anchors.centerIn: parent
          text: {
            if (ClockManager.pomodoroRunning) return "Duraklat"
            if (ClockManager.pomodoroRemainingSec < ClockManager.pomodoroTotalSec && ClockManager.pomodoroRemainingSec > 0) return "Devam Et"
            return "Başlat"
          }
          color: ClockManager.pomodoroRunning ? root.phaseAccent : ClockManager.contrastTextOn(root.phaseAccent)
          font.family: Style.fontText
          font.pixelSize: 12
          font.weight: Font.Bold
        }

        HoverHandler { id: playHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: ClockManager.togglePomodoro() }
      }
    }
  }

  // ===========================================================================
  // VIEW 2: CUSTOM DURATION & TARGET BENTO SETTINGS
  // ===========================================================================
  Rectangle {
    anchors.fill: parent
    radius: 16
    color: Style.surface
    border.color: Style.borderSubtle
    border.width: 1
    visible: root.showSettingsView

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 14
      spacing: 10

      Text {
        text: "Pomodoro Süre ve Hedef Ayarları"
        color: Style.textPrimary
        font.family: Style.fontDisplay
        font.pixelSize: 13
        font.weight: Font.DemiBold
      }

      // 3 Clean Bento Stepper Rows
      Repeater {
        model: [
          { "title": "Çalışma Süresi", "subtitle": "5 dk adımlarla", "val": ClockManager.pomodoroWorkMinutes + " dk", "accent": Style.accent, "key": "work" },
          { "title": "Mola Süresi", "subtitle": "1 dk adımlarla", "val": ClockManager.pomodoroBreakMinutes + " dk", "accent": Style.accentSecondary, "key": "break" },
          { "title": "Günlük Hedef", "subtitle": "Toplam çalışma seansı", "val": ClockManager.pomodoroTargetSessions + " Seans", "accent": Style.accent, "key": "target" }
        ]

        delegate: Rectangle {
          required property var modelData
          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: 12
          color: Style.surfaceVariant
          border.color: Style.borderSubtle
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
            spacing: 10

            Column {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: 1

              Text {
                text: modelData.title
                color: Style.textPrimary
                font.family: Style.fontText
                font.pixelSize: 12
                font.weight: Font.DemiBold
              }
              Text {
                text: modelData.subtitle
                color: Style.textMuted
                font.family: Style.fontText
                font.pixelSize: 10
              }
            }

            Rectangle {
              width: 30
              height: 28
              radius: 8
              color: decH.hovered ? Style.surfaceHover : Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              Text { anchors.centerIn: parent; text: "−"; color: Style.textPrimary; font.pixelSize: 14; font.weight: Font.Bold }
              HoverHandler { id: decH; cursorShape: Qt.PointingHandCursor }
              TapHandler {
                onTapped: {
                  if (modelData.key === "work") ClockManager.setWorkMinutes(ClockManager.pomodoroWorkMinutes - 5)
                  else if (modelData.key === "break") ClockManager.setBreakMinutes(ClockManager.pomodoroBreakMinutes - 1)
                  else ClockManager.setTargetSessions(ClockManager.pomodoroTargetSessions - 1)
                }
              }
            }

            Text {
              text: modelData.val
              color: modelData.accent
              font.family: Style.fontDisplay
              font.pixelSize: 13
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
              Layout.preferredWidth: 74
              horizontalAlignment: Text.AlignHCenter
            }

            Rectangle {
              width: 30
              height: 28
              radius: 8
              color: incH.hovered ? Style.surfaceHover : Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              Text { anchors.centerIn: parent; text: "+"; color: Style.textPrimary; font.pixelSize: 14; font.weight: Font.Bold }
              HoverHandler { id: incH; cursorShape: Qt.PointingHandCursor }
              TapHandler {
                onTapped: {
                  if (modelData.key === "work") ClockManager.setWorkMinutes(ClockManager.pomodoroWorkMinutes + 5)
                  else if (modelData.key === "break") ClockManager.setBreakMinutes(ClockManager.pomodoroBreakMinutes + 1)
                  else ClockManager.setTargetSessions(ClockManager.pomodoroTargetSessions + 1)
                }
              }
            }
          }
        }
      }

      // Done Button
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        radius: 12
        color: donePomoH.hovered ? Style.accentHover : Style.accent

        Text {
          anchors.centerIn: parent
          text: "Tamam"
          color: ClockManager.contrastTextOn(Style.accent)
          font.family: Style.fontText
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }

        HoverHandler { id: donePomoH; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.showSettingsView = false }
      }
    }
  }
}
