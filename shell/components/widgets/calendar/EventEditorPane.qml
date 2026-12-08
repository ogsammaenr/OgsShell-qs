import QtQuick
import QtQuick.Layouts
import "../../.."
import "CalendarHelper.js" as Cal

Item {
  id: root

  required property var ipc
  property string targetDateStr: Cal.todayString()
  property var editingEvent: null // null = create mode, object = edit mode

  signal closed()
  signal saved()

  readonly property bool isEditMode: root.editingEvent !== null && root.editingEvent !== undefined && !!root.editingEvent.id

  property string draftTitle: ""
  property string draftDescription: ""
  property bool draftAllDay: false
  property int draftHour: 12
  property int draftMinute: 0
  property string draftColorToken: "accent"
  property int draftReminderMinutes: 15

  readonly property string formattedTime: Cal.pad2(draftHour) + ":" + Cal.pad2(draftMinute)

  function resolveTokenColor(token) {
    let _theme = Style.activeThemeId
    return Cal.resolveEventColor(token, Style)
  }

  function loadFromEvent(evt, dateStr) {
    if (evt && evt.id) {
      root.editingEvent = evt
      root.targetDateStr = evt.date || dateStr || Cal.todayString()
      root.draftTitle = evt.title || ""
      root.draftDescription = evt.description || ""
      root.draftAllDay = !!evt.all_day
      root.draftColorToken = Cal.normalizeColorToken(evt.color)
      root.draftReminderMinutes = (evt.notify_before_minutes !== undefined && evt.notify_before_minutes !== null) ? evt.notify_before_minutes : 15

      let h = 12
      let m = 0
      if (evt.time && evt.time.indexOf(":") > 0) {
        let parts = evt.time.split(":")
        let ph = parseInt(parts[0], 10)
        let pm = parseInt(parts[1], 10)
        if (!isNaN(ph) && ph >= 0 && ph <= 23) h = ph
        if (!isNaN(pm) && pm >= 0 && pm <= 59) m = pm
      }
      root.draftHour = h
      root.draftMinute = m
    } else {
      root.editingEvent = null
      root.targetDateStr = dateStr || Cal.todayString()
      root.draftTitle = ""
      root.draftDescription = ""
      root.draftAllDay = false
      let now = new Date()
      let nextH = (now.getHours() + 1) % 24
      root.draftHour = nextH
      root.draftMinute = 0
      root.draftColorToken = "accent"
      root.draftReminderMinutes = 15
    }

    titleInput.text = root.draftTitle
    descInput.text = root.draftDescription
    focusTimer.restart()
  }

  function adjustHour(delta) {
    let next = (root.draftHour + delta) % 24
    if (next < 0) next += 24
    root.draftHour = next
  }

  function adjustMinute(delta) {
    let next = (root.draftMinute + delta) % 60
    if (next < 0) next += 60
    root.draftMinute = next
  }

  function submitEvent() {
    let title = titleInput.text.trim()
    if (title.length === 0 || !root.ipc) return
    let desc = descInput.text.trim()

    if (root.isEditMode) {
      root.ipc.updateCalendarEvent(root.editingEvent.id, {
        "title": title,
        "description": desc,
        "date": root.targetDateStr,
        "time": root.draftAllDay ? "" : root.formattedTime,
        "all_day": root.draftAllDay,
        "color": root.draftColorToken,
        "notify_before_minutes": root.draftReminderMinutes
      })
    } else {
      root.ipc.addCalendarEvent(
        title,
        root.targetDateStr,
        root.draftAllDay ? "" : root.formattedTime,
        root.draftReminderMinutes,
        desc,
        root.draftAllDay,
        root.draftColorToken
      )
    }
    root.saved()
  }

  function deleteCurrentEvent() {
    if (!root.isEditMode || !root.ipc) return
    root.ipc.deleteCalendarEvent(root.editingEvent.id)
    root.closed()
  }

  Timer {
    id: focusTimer
    interval: 40
    repeat: false
    onTriggered: {
      titleInput.forceActiveFocus()
      titleInput.cursorPosition = titleInput.text.length
    }
  }

  readonly property color activeCatColor: resolveTokenColor(root.draftColorToken)

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: 12
    spacing: 8

    // =========================================================================
    // Header: Mode Title + Interactive Date Badge (updates when clicking left grid)
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      spacing: 6

      Text {
        text: root.isEditMode ? "Etkinliği Düzenle" : "Yeni Etkinlik"
        font.family: Style.fontDisplay
        font.pixelSize: 13
        font.weight: Font.Bold
        color: Style.textPrimary
        Layout.fillWidth: true
        elide: Text.ElideRight
      }

      Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: Math.min(124, datePillText.implicitWidth + 14)
        radius: 11
        color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.16)
        border.color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.38)
        border.width: 1

        Text {
          id: datePillText
          anchors.centerIn: parent
          text: Cal.formatTurkishShortDate(root.targetDateStr) + " · Soldan seç"
          font.family: Style.fontText
          font.pixelSize: 9
          font.weight: Font.DemiBold
          color: Style.accent
          elide: Text.ElideRight
          width: Math.min(implicitWidth, parent.width - 10)
        }
      }
    }

    // =========================================================================
    // Title Input
    // =========================================================================
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 32
      radius: 10
      color: Style.surfaceVariant
      border.color: titleInput.activeFocus ? Style.accent : Style.border
      border.width: 1

      Behavior on border.color { ColorAnimation { duration: 140 } }

      TextInput {
        id: titleInput
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        color: Style.textPrimary
        selectionColor: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35)
        selectedTextColor: Style.textPrimary
        font.family: Style.fontText
        font.pixelSize: 12
        font.weight: Font.Medium
        selectByMouse: true
        clip: true
        onTextChanged: root.draftTitle = text
        onAccepted: root.submitEvent()
        Keys.onEscapePressed: root.closed()

        Text {
          anchors.fill: parent
          verticalAlignment: Text.AlignVCenter
          text: "Etkinlik başlığı..."
          color: Style.textMuted
          font.family: Style.fontText
          font.pixelSize: 11
          visible: !titleInput.text && !titleInput.activeFocus
        }
      }
    }

    // =========================================================================
    // Description Input (Optional Note)
    // =========================================================================
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 30
      radius: 10
      color: Style.surface
      border.color: descInput.activeFocus ? Style.accent : Style.borderSubtle
      border.width: 1

      Behavior on border.color { ColorAnimation { duration: 140 } }

      TextInput {
        id: descInput
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        color: Style.textSecondary
        selectionColor: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35)
        selectedTextColor: Style.textPrimary
        font.family: Style.fontText
        font.pixelSize: 11
        selectByMouse: true
        clip: true
        onTextChanged: root.draftDescription = text
        onAccepted: root.submitEvent()
        Keys.onEscapePressed: root.closed()

        Text {
          anchors.fill: parent
          verticalAlignment: Text.AlignVCenter
          text: "Not veya açıklama (isteğe bağlı)..."
          color: Style.textMuted
          font.family: Style.fontText
          font.pixelSize: 10
          visible: !descInput.text && !descInput.activeFocus
        }
      }
    }

    // =========================================================================
    // All-Day Switch + Compact Tabular Time Stepper Row
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      spacing: 6

      // All-Day Toggle Card
      Rectangle {
        Layout.preferredWidth: 98
        Layout.preferredHeight: 36
        radius: 10
        color: allDayHover.hovered ? Style.surfaceHover : Style.surface
        border.color: root.draftAllDay ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.40) : Style.borderSubtle
        border.width: 1

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 8
          anchors.rightMargin: 8
          spacing: 4

          Text {
            text: "Tüm Gün"
            font.family: Style.fontText
            font.pixelSize: 10
            font.weight: Font.Medium
            color: root.draftAllDay ? Style.textPrimary : Style.textSecondary
            Layout.fillWidth: true
          }

          Rectangle {
            width: 30
            height: 16
            radius: 8
            color: root.draftAllDay ? Style.accent : Style.surfaceVariant

            Behavior on color { ColorAnimation { duration: 150 } }

            Rectangle {
              width: 12
              height: 12
              radius: 6
              y: 2
              x: root.draftAllDay ? 16 : 2
              color: root.draftAllDay ? Cal.contrastTextOn(Style.accent) : Style.textSecondary

              Behavior on x {
                SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 }
              }
            }
          }
        }

        HoverHandler { id: allDayHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.draftAllDay = !root.draftAllDay }
      }

      // Time Stepper Card (Scroll / Left-Right Click on HH & MM)
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        radius: 10
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        opacity: root.draftAllDay ? 0.45 : 1.0

        Behavior on opacity { NumberAnimation { duration: 140 } }

        Item {
          anchors.fill: parent
          visible: root.draftAllDay

          Text {
            anchors.centerIn: parent
            text: "Tüm gün etkinliği"
            font.family: Style.fontText
            font.pixelSize: 10
            color: Style.textMuted
          }
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 8
          anchors.rightMargin: 8
          spacing: 4
          visible: !root.draftAllDay

          Text {
            text: "Saat"
            font.family: Style.fontText
            font.pixelSize: 10
            color: Style.textMuted
          }

          Item { Layout.fillWidth: true }

          // Hour Tile (Click: +1, Right-click: -1, Wheel: +/-1)
          Rectangle {
            width: 32
            height: 24
            radius: 7
            color: hourArea.containsMouse ? Style.surfaceActive : Style.surfaceVariant
            border.color: hourArea.containsMouse ? Style.accent : Style.borderSubtle
            border.width: 1

            Text {
              anchors.centerIn: parent
              text: Cal.pad2(root.draftHour)
              font.family: Style.fontDisplay
              font.pixelSize: 12
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
              color: Style.textPrimary
            }

            MouseArea {
              id: hourArea
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                root.adjustHour(mouse.button === Qt.RightButton ? -1 : 1)
              }
              onWheel: wheel => {
                root.adjustHour(wheel.angleDelta.y > 0 ? 1 : -1)
                wheel.accepted = true
              }
            }
          }

          Text {
            text: ":"
            font.family: Style.fontDisplay
            font.pixelSize: 12
            font.weight: Font.Bold
            color: Style.accent
          }

          // Minute Tile (Click: +5, Right-click: -5, Wheel: +/-5)
          Rectangle {
            width: 32
            height: 24
            radius: 7
            color: minArea.containsMouse ? Style.surfaceActive : Style.surfaceVariant
            border.color: minArea.containsMouse ? Style.accent : Style.borderSubtle
            border.width: 1

            Text {
              anchors.centerIn: parent
              text: Cal.pad2(root.draftMinute)
              font.family: Style.fontDisplay
              font.pixelSize: 12
              font.weight: Font.Bold
              font.features: ({ "tnum": 1 })
              color: Style.textPrimary
            }

            MouseArea {
              id: minArea
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                root.adjustMinute(mouse.button === Qt.RightButton ? -5 : 5)
              }
              onWheel: wheel => {
                root.adjustMinute(wheel.angleDelta.y > 0 ? 5 : -5)
                wheel.accepted = true
              }
            }
          }
        }
      }
    }

    // =========================================================================
    // Category Color Dots (Theme-Reactive Semantic Tokens)
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 4

      Text {
        text: "KATEGORİ RENGİ"
        font.family: Style.fontText
        font.pixelSize: 9
        font.weight: Font.Bold
        font.letterSpacing: 0.7
        color: Style.textMuted
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
          model: Cal.categoryTokens

          delegate: Item {
            required property var modelData
            readonly property color swatchColor: root.resolveTokenColor(modelData.key)
            readonly property bool isSel: root.draftColorToken === modelData.key

            width: 22
            height: 22

            Rectangle {
              anchors.centerIn: parent
              width: isSel ? 22 : 18
              height: isSel ? 22 : 18
              radius: width / 2
              color: "transparent"
              border.color: isSel ? swatchColor : "transparent"
              border.width: isSel ? 2 : 0

              Behavior on width { NumberAnimation { duration: 120 } }
              Behavior on height { NumberAnimation { duration: 120 } }

              Rectangle {
                anchors.centerIn: parent
                width: isSel ? 14 : 16
                height: isSel ? 14 : 16
                radius: width / 2
                color: swatchColor
                opacity: (isSel || swatchHover.hovered) ? 1.0 : 0.78
              }
            }

            HoverHandler { id: swatchHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.draftColorToken = modelData.key }
          }
        }

        Item { Layout.fillWidth: true }
      }
    }

    // =========================================================================
    // Reminder Pills (Backend-Faithful: 0, 5, 15, 30, 60 min)
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 4

      Text {
        text: "HATIRLATMA"
        font.family: Style.fontText
        font.pixelSize: 9
        font.weight: Font.Bold
        font.letterSpacing: 0.7
        color: Style.textMuted
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
          model: Cal.reminderOptions

          delegate: Rectangle {
            required property var modelData
            readonly property bool isSel: root.draftReminderMinutes === modelData.minutes

            Layout.fillWidth: true
            Layout.preferredHeight: 22
            radius: 11
            color: isSel
              ? Qt.rgba(root.activeCatColor.r, root.activeCatColor.g, root.activeCatColor.b, 0.22)
              : (remHover.hovered ? Style.surfaceHover : Style.surfaceVariant)
            border.color: isSel
              ? Qt.rgba(root.activeCatColor.r, root.activeCatColor.g, root.activeCatColor.b, 0.55)
              : "transparent"
            border.width: 1

            Text {
              anchors.centerIn: parent
              text: root.draftAllDay ? modelData.allDayLabel : modelData.label
              font.family: Style.fontText
              font.pixelSize: 9
              font.weight: isSel ? Font.Bold : Font.Medium
              color: isSel ? root.activeCatColor : Style.textSecondary
            }

            HoverHandler { id: remHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.draftReminderMinutes = modelData.minutes }
          }
        }
      }
    }

    Item { Layout.fillHeight: true }

    // =========================================================================
    // Bottom Action Buttons (Delete / Cancel / Save)
    // =========================================================================
    RowLayout {
      Layout.fillWidth: true
      spacing: 6

      // Delete (Edit Mode Only)
      Rectangle {
        visible: root.isEditMode
        Layout.preferredWidth: 44
        Layout.preferredHeight: 30
        radius: 10
        color: delHover.hovered
          ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.28)
          : Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.14)
        border.color: Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.38)
        border.width: 1

        Text {
          anchors.centerIn: parent
          text: "Sil"
          font.family: Style.fontText
          font.pixelSize: 11
          font.weight: Font.DemiBold
          color: Style.accentRed
        }

        HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.deleteCurrentEvent() }
      }

      // Cancel
      Rectangle {
        Layout.preferredWidth: 56
        Layout.preferredHeight: 30
        radius: 10
        color: cancelHover.hovered ? Style.surfaceHover : Style.surfaceVariant

        Text {
          anchors.centerIn: parent
          text: "İptal"
          font.family: Style.fontText
          font.pixelSize: 11
          font.weight: Font.Medium
          color: Style.textSecondary
        }

        HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.closed() }
      }

      // Save
      Rectangle {
        id: saveBtn
        readonly property bool canSave: root.draftTitle.trim().length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: 10
        color: saveBtn.canSave ? (saveHover.hovered ? Style.accentHover : Style.accent) : Style.surfaceVariant
        opacity: saveBtn.canSave ? 1.0 : 0.55

        Behavior on color { ColorAnimation { duration: 130 } }

        Text {
          anchors.centerIn: parent
          text: root.isEditMode ? "Güncelle" : "Kaydet"
          font.family: Style.fontText
          font.pixelSize: 11
          font.weight: Font.Bold
          color: saveBtn.canSave ? Cal.contrastTextOn(Style.accent) : Style.textMuted
        }

        HoverHandler { id: saveHover; cursorShape: saveBtn.canSave ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler {
          onTapped: {
            if (saveBtn.canSave) root.submitEvent()
          }
        }
      }
    }
  }
}
