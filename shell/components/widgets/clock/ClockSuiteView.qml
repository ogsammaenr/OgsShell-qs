import QtQuick
import QtQuick.Layouts
import "../../.."

Item {
  id: root

  property var ipc
  property string activeTab: "WORLD" // "WORLD" | "POMODORO" | "STOPWATCH" | "ALARMS"

  readonly property int activeIndex: {
    if (activeTab === "WORLD") return 0
    if (activeTab === "POMODORO") return 1
    if (activeTab === "STOPWATCH") return 2
    if (activeTab === "ALARMS") return 3
    return 0
  }

  // Dynamic theme accent unified across tabs (follows Style.accent & Style.accentSecondary)
  readonly property color activeTabAccent: {
    if (activeTab === "POMODORO" && ClockManager.pomodoroPhase === "break") return Style.accentSecondary
    return Style.accent
  }

  readonly property var tabModel: [
    { "id": "WORLD", "label": "Saat", "live": false, "liveColor": Style.accent },
    { "id": "POMODORO", "label": "Pomodoro", "live": ClockManager.pomodoroRunning, "liveColor": ClockManager.pomodoroPhase === "work" ? Style.accent : Style.accentSecondary },
    { "id": "STOPWATCH", "label": "Kronometre", "live": ClockManager.stopwatchRunning, "liveColor": Style.accent },
    { "id": "ALARMS", "label": "Alarmlar", "live": false, "liveColor": Style.accent }
  ]

  ColumnLayout {
    anchors.fill: parent
    spacing: 10

    // =========================================================================
    // Bento Cockpit Top Segmented Pill Bar (Theme-Reactive Accent Thumb)
    // =========================================================================
    Rectangle {
      id: segmentTrack
      Layout.fillWidth: true
      Layout.preferredHeight: 34
      radius: 17
      color: Style.surface
      border.color: Style.borderSubtle
      border.width: 1

      // Sliding Theme-Tinted Selection Capsule
      Rectangle {
        id: selectionThumb
        y: 3
        height: parent.height - 6
        width: (segmentTrack.width - 8) / 4
        x: 4 + (root.activeIndex * width)
        radius: 14
        color: Qt.rgba(root.activeTabAccent.r, root.activeTabAccent.g, root.activeTabAccent.b, 0.20)
        border.color: Qt.rgba(root.activeTabAccent.r, root.activeTabAccent.g, root.activeTabAccent.b, 0.42)
        border.width: 1

        Behavior on x {
          SpringAnimation {
            spring: 28.0
            damping: 0.78
            epsilon: 0.01
          }
        }
        Behavior on color { ColorAnimation { duration: 180 } }
        Behavior on border.color { ColorAnimation { duration: 180 } }
      }

      // Segment Labels + Live Activity Dots
      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 0

        Repeater {
          model: root.tabModel

          delegate: Item {
            required property var modelData
            readonly property bool isSel: root.activeTab === modelData.id

            Layout.fillWidth: true
            Layout.fillHeight: true

            Row {
              anchors.centerIn: parent
              spacing: 6

              Rectangle {
                visible: modelData.live
                width: 6
                height: 6
                radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: modelData.liveColor

                SequentialAnimation on opacity {
                  running: modelData.live
                  loops: Animation.Infinite
                  NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                  NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                }
              }

              Text {
                text: modelData.label
                font.family: Style.fontText
                font.pixelSize: 12
                font.weight: isSel ? Font.DemiBold : Font.Medium
                color: isSel ? Style.textPrimary : (segHover.hovered ? Style.textPrimary : Style.textSecondary)

                Behavior on color { ColorAnimation { duration: 120 } }
              }
            }

            HoverHandler { id: segHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.activeTab = modelData.id }
          }
        }
      }
    }

    // =========================================================================
    // Tab Content Canvas (Lazy Loaded Bento Modules)
    // =========================================================================
    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      Loader {
        anchors.fill: parent
        active: root.activeTab === "WORLD"
        visible: active
        opacity: active ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        sourceComponent: WorldClockTab {
          ipc: root.ipc
          onNavigateToTab: tabName => { root.activeTab = tabName }
        }
      }

      Loader {
        anchors.fill: parent
        active: root.activeTab === "POMODORO"
        visible: active
        opacity: active ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        sourceComponent: PomodoroTab {}
      }

      Loader {
        anchors.fill: parent
        active: root.activeTab === "STOPWATCH"
        visible: active
        opacity: active ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        sourceComponent: StopwatchTab {}
      }

      Loader {
        anchors.fill: parent
        active: root.activeTab === "ALARMS"
        visible: active
        opacity: active ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        sourceComponent: AlarmsTab {
          ipc: root.ipc
        }
      }
    }
  }
}
