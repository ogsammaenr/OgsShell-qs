import QtQuick
import QtQuick.Layouts
import "../../.."

Item {
  id: root

  readonly property var stats: ClockManager.stopwatchStats
  readonly property string mainTimePart: {
    let s = ClockManager.stopwatchFormattedTime
    let dot = s.indexOf(".")
    return dot !== -1 ? s.substring(0, dot) : s
  }
  readonly property string fracTimePart: {
    let s = ClockManager.stopwatchFormattedTime
    let dot = s.indexOf(".")
    return dot !== -1 ? s.substring(dot) : ".00"
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: 10

    // =========================================================================
    // TOP WIDE GLASS COUNTER BENTO
    // =========================================================================
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 82
      radius: 16
      color: Style.surface
      border.color: ClockManager.stopwatchRunning
        ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.42)
        : Style.borderSubtle
      border.width: 1

      Behavior on border.color { ColorAnimation { duration: 160 } }

      Column {
        anchors.centerIn: parent
        spacing: 2

        Row {
          anchors.horizontalCenter: parent.horizontalCenter

          Text {
            text: root.mainTimePart
            color: Style.textPrimary
            font.family: Style.fontDisplay
            font.pixelSize: 40
            font.weight: Font.Bold
            font.letterSpacing: -1.0
            font.features: ({ "tnum": 1 })
          }

          Text {
            text: root.fracTimePart
            color: Style.accent
            font.family: Style.fontDisplay
            font.pixelSize: 40
            font.weight: Font.Bold
            font.letterSpacing: -1.0
            font.features: ({ "tnum": 1 })
          }
        }

        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 6

          Rectangle {
            width: 6
            height: 6
            radius: 3
            anchors.verticalCenter: parent.verticalCenter
            color: ClockManager.stopwatchRunning ? Style.accent : (ClockManager.stopwatchElapsedMs > 0 ? Style.accentSecondary : Style.textMuted)
          }

          Text {
            text: {
              let lapTxt = root.stats.count > 0 ? (" · " + root.stats.count + " TUR") : ""
              if (ClockManager.stopwatchRunning) return "AKTİF" + lapTxt
              if (ClockManager.stopwatchElapsedMs > 0) return "DURAKLATILDI" + lapTxt
              return "HAZIR"
            }
            color: ClockManager.stopwatchRunning ? Style.accent : Style.textSecondary
            font.family: Style.fontText
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.8
          }
        }
      }
    }

    // =========================================================================
    // MIDDLE SPLIT BENTO: Lap Statistics (Left) + Lap History Feed (Right)
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: 10

      // Left Bento Tile: Live Lap Statistics
      Rectangle {
        Layout.preferredWidth: 142
        Layout.fillHeight: true
        radius: 15
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 12
          spacing: 4

          Column {
            Layout.fillWidth: true
            spacing: 1
            Text {
              text: "EN HIZLI"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.7
            }
            Text {
              text: root.stats.fastestMs >= 0 ? ClockManager.formatMs(root.stats.fastestMs, true) : "--:--.--"
              color: root.stats.fastestMs >= 0 ? Style.accentGreen : Style.textMuted
              font.family: Style.fontDisplay
              font.pixelSize: 15
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
            }
          }

          Rectangle { Layout.fillWidth: true; height: 1; color: Style.borderSubtle }

          Column {
            Layout.fillWidth: true
            spacing: 1
            Text {
              text: "ORTALAMA"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.7
            }
            Text {
              text: root.stats.avgMs >= 0 ? ClockManager.formatMs(root.stats.avgMs, true) : "--:--.--"
              color: root.stats.avgMs >= 0 ? Style.textPrimary : Style.textMuted
              font.family: Style.fontDisplay
              font.pixelSize: 15
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
            }
          }

          Rectangle { Layout.fillWidth: true; height: 1; color: Style.borderSubtle }

          Column {
            Layout.fillWidth: true
            spacing: 1
            Text {
              text: "EN YAVAŞ"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.7
            }
            Text {
              text: root.stats.slowestMs >= 0 ? ClockManager.formatMs(root.stats.slowestMs, true) : "--:--.--"
              color: root.stats.slowestMs >= 0 ? Style.accentRed : Style.textMuted
              font.family: Style.fontDisplay
              font.pixelSize: 13
              font.weight: Font.DemiBold
              font.features: ({ "tnum": 1 })
            }
          }
        }
      }

      // Right Bento Tile: Scrollable Lap History
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 15
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        clip: true

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 10
          spacing: 6

          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Text {
              text: "TUR GEÇMİŞİ"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }
            Item { Layout.fillWidth: true }
            Text {
              visible: root.stats.count > 0
              text: "ARALIK / TOPLAM"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: Font.Medium
            }
          }

          ListView {
            id: lapsListView
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: ClockManager.stopwatchLaps
            clip: true
            spacing: 2

            delegate: Item {
              required property var modelData
              readonly property bool isFastest: root.stats.fastestLap === modelData.lapNumber
              readonly property bool isSlowest: root.stats.slowestLap === modelData.lapNumber
              readonly property color rowColor: isFastest ? Style.accentGreen : (isSlowest ? Style.accentRed : Style.textPrimary)

              width: lapsListView.width
              height: 26

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 6

                Text {
                  text: "Tur " + modelData.lapNumber
                  color: isFastest || isSlowest ? rowColor : Style.textSecondary
                  font.family: Style.fontText
                  font.pixelSize: 11
                  font.weight: isFastest ? Font.Bold : Font.Medium
                  Layout.preferredWidth: 50
                }

                Text {
                  text: "+" + modelData.lapFormatted
                  color: isFastest || isSlowest ? rowColor : Style.textSecondary
                  font.family: Style.fontDisplay
                  font.pixelSize: 11
                  font.weight: isFastest ? Font.Bold : Font.Normal
                  font.features: ({ "tnum": 1 })
                  Layout.fillWidth: true
                }

                Text {
                  text: modelData.totalFormatted
                  color: rowColor
                  font.family: Style.fontDisplay
                  font.pixelSize: 11
                  font.weight: Font.DemiBold
                  font.features: ({ "tnum": 1 })
                }
              }

              Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Style.borderSubtle
              }
            }

            // Empty placeholder
            Text {
              anchors.centerIn: parent
              visible: ClockManager.stopwatchLaps.length === 0
              text: "Tur kaydetmek için 'Tur Al' butonuna basın"
              color: Style.textMuted
              font.family: Style.fontText
              font.pixelSize: 11
            }
          }
        }
      }
    }

    // =========================================================================
    // BOTTOM ACTION DOCK
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      Layout.fillHeight: false
      Layout.preferredHeight: 38
      Layout.maximumHeight: 38
      spacing: 10

      // Left: Lap / Reset Button
      Rectangle {
        Layout.preferredWidth: 142
        Layout.fillHeight: true
        radius: 13
        color: lapHover.hovered ? Style.surfaceHover : Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        opacity: (ClockManager.stopwatchRunning || ClockManager.stopwatchElapsedMs > 0) ? 1.0 : 0.45

        HoverHandler { id: lapHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
          onTapped: {
            if (ClockManager.stopwatchRunning) {
              ClockManager.lapStopwatch()
            } else if (ClockManager.stopwatchElapsedMs > 0) {
              ClockManager.resetStopwatch()
            }
          }
        }

        Text {
          anchors.centerIn: parent
          text: ClockManager.stopwatchRunning ? "Tur Al" : "Sıfırla"
          color: Style.textPrimary
          font.family: Style.fontText
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }
      }

      // Right: Start / Stop Button (Active Theme Accent / Stop Red)
      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 13
        color: ClockManager.stopwatchRunning
          ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, startHover.hovered ? 0.30 : 0.20)
          : (startHover.hovered ? Style.accentHover : Style.accent)
        border.color: ClockManager.stopwatchRunning
          ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.52)
          : "transparent"
        border.width: ClockManager.stopwatchRunning ? 1 : 0

        Behavior on color { ColorAnimation { duration: 130 } }

        HoverHandler { id: startHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: ClockManager.toggleStopwatch() }

        Text {
          anchors.centerIn: parent
          text: ClockManager.stopwatchRunning ? "Durdur" : (ClockManager.stopwatchElapsedMs > 0 ? "Devam Et" : "Başlat")
          color: ClockManager.stopwatchRunning ? Style.accentRed : ClockManager.contrastTextOn(Style.accent)
          font.family: Style.fontText
          font.pixelSize: 12
          font.weight: Font.Bold
        }
      }
    }
  }
}
