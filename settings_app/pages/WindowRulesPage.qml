import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme"
import "../backend"
import "../components"

Flickable {
  id: root

  property var ipc: null
  signal notifyToast(string msg, bool isErr)

  contentWidth: width
  contentHeight: mainCol.implicitHeight + 52
  clip: true
  boundsBehavior: Flickable.StopAtBounds
  acceptedButtons: Qt.NoButton

  ScrollBar.vertical: ScrollBar {
    policy: ScrollBar.AsNeeded
    width: 6
  }

  // =========================================================================
  // Reactive State from Go Backend
  // =========================================================================
  readonly property var rulesData: (ipc && ipc.windowRulesState) ? ipc.windowRulesState : null
  readonly property var allRules: (rulesData && Array.isArray(rulesData.rules)) ? rulesData.rules : []
  readonly property var templates: (rulesData && Array.isArray(rulesData.templates)) ? rulesData.templates : []
  readonly property bool pendingApply: !!(rulesData && rulesData.pending_apply)
  readonly property string fullGeneratedLua: (rulesData && rulesData.generated_lua) ? rulesData.generated_lua : ""
  readonly property bool autoApplyEnabled: Config.settingsAppWindowRulesAutoApply

  // View State
  property bool editingMode: false
  property bool showTemplates: false
  property string searchQuery: ""
  property string statusFilter: "all" // "all" | "enabled" | "disabled"

  readonly property bool isFiltered: searchQuery.trim().length > 0 || statusFilter !== "all"

  readonly property var filterTabs: [
    { "id": "all", "label": "Tümü" },
    { "id": "enabled", "label": "Aktif" },
    { "id": "disabled", "label": "Pasif" }
  ]

  readonly property var filteredRules: {
    let q = (searchQuery || "").trim().toLowerCase()
    let out = []
    for (let i = 0; i < allRules.length; i++) {
      let r = allRules[i]
      if (!r) continue
      if (statusFilter === "enabled" && !r.enabled) continue
      if (statusFilter === "disabled" && r.enabled) continue
      if (q.length > 0) {
        let m = r.match || {}
        let hay = ((r.name || "") + " " + (r.description || "") + " " + (m.class || "") + " " + (m.title || "") + " " + (m.initial_class || "") + " " + (m.workspace || "")).toLowerCase()
        if (hay.indexOf(q) === -1) continue
      }
      out.push(r)
    }
    return out
  }

  // =========================================================================
  // Helpers
  // =========================================================================
  function hydrateFromIpc() {
    if (!ipc) return
    ipc.getWindowRules()
  }

  onIpcChanged: hydrateFromIpc()
  Component.onCompleted: hydrateFromIpc()

  function openNewRule(templateRule) {
    let seed = templateRule ? JSON.parse(JSON.stringify(templateRule)) : {
      "id": "",
      "name": "",
      "description": "",
      "enabled": true,
      "match": {},
      "match_modes": { "class": "exact", "title": "exact" },
      "effects": { "float": true }
    }
    ruleEditor.loadRule(seed, true)
    root.showTemplates = false
    root.editingMode = true
    root.contentY = 0
  }

  function openEditRule(ruleObj) {
    if (!ruleObj) return
    ruleEditor.loadRule(JSON.parse(JSON.stringify(ruleObj)), false)
    root.showTemplates = false
    root.editingMode = true
    root.contentY = 0
  }

  function moveRule(index, delta) {
    if (!ipc || root.isFiltered) return
    let target = index + delta
    if (target < 0 || target >= allRules.length) return
    let ids = []
    for (let i = 0; i < allRules.length; i++) ids.push(allRules[i].id)
    let tmp = ids[index]
    ids[index] = ids[target]
    ids[target] = tmp
    ipc.reorderWindowRules(ids, root.autoApplyEnabled)
    root.notifyToast(
      root.autoApplyEnabled ? "Kural sırası güncellendi ve uygulandı." : "Kural sırası güncellendi (uygulama bekliyor).",
      false
    )
  }

  function summarizeMatch(ruleObj) {
    let m = (ruleObj && ruleObj.match) ? ruleObj.match : {}
    let parts = []
    if (m.class) parts.push("class: " + m.class)
    if (m.title) parts.push("title: " + m.title)
    if (m.initial_class) parts.push("initClass: " + m.initial_class)
    if (m.initial_title) parts.push("initTitle: " + m.initial_title)
    if (m.workspace) parts.push("ws: " + m.workspace)
    if (m.tag) parts.push("tag: " + m.tag)
    if (m.xwayland === true) parts.push("xwayland")
    if (m.float === true) parts.push("float")
    if (m.float === false) parts.push("tiled")
    return parts
  }

  function summarizeEffects(ruleObj) {
    let e = (ruleObj && ruleObj.effects) ? ruleObj.effects : {}
    let pills = []
    if (e.float) pills.push("Float")
    if (e.tile) pills.push("Tile")
    if (e.center) pills.push("Ortala")
    if (e.pin) pills.push("Pin")
    if (e.size && e.size.enabled && e.size.width && e.size.height) {
      pills.push(e.size.width + "×" + e.size.height)
    }
    if (e.move && e.move.enabled && e.move.x && e.move.y) {
      pills.push("Konum: " + e.move.x + ", " + e.move.y)
    }
    if (e.workspace) pills.push("WS " + e.workspace)
    if (e.opacity && e.opacity.enabled) {
      pills.push("Opaklık %" + Math.round((e.opacity.active || 1) * 100))
    }
    if (e.no_blur) pills.push("Blur Yok")
    if (e.no_shadow) pills.push("Gölge Yok")
    if (e.no_anim) pills.push("Anim Yok")
    if (e.border_size !== undefined && e.border_size !== null) pills.push("Kenarlık " + e.border_size + "px")
    if (e.rounding !== undefined && e.rounding !== null) pills.push("Köşe " + e.rounding + "px")
    if (e.keep_aspect_ratio) pills.push("Oran Koru")
    if (e.fullscreen) pills.push("Tam Ekran")
    if (e.maximize) pills.push("Kapla")
    if (e.idle_inhibit) pills.push("Uyku: " + e.idle_inhibit)
    if (e.raw_effects && Object.keys(e.raw_effects).length > 0) {
      pills.push("+" + Object.keys(e.raw_effects).length + " Ham")
    }
    return pills
  }

  Connections {
    target: root.ipc
    function onWindowRulesError(errMsg) {
      root.notifyToast(errMsg || "Kural işlemi başarısız.", true)
    }
  }

  // =========================================================================
  // MAIN CONTENT COLUMN
  // =========================================================================
  ColumnLayout {
    id: mainCol
    width: parent.width - 48
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    anchors.topMargin: 22
    spacing: 18

    // -----------------------------------------------------------------------
    // PENDING APPLY BAR (Visible when Manual Mode has unapplied changes)
    // -----------------------------------------------------------------------
    Rectangle {
      visible: root.pendingApply
      Layout.fillWidth: true
      implicitHeight: pendingRow.implicitHeight + 22
      radius: 10
      color: Qt.alpha(Style.accentOrange, 0.14)
      border.color: Qt.alpha(Style.accentOrange, 0.50)
      border.width: 1

      RowLayout {
        id: pendingRow
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 12

        Text {
          text: "󰀦"
          font.pixelSize: Config.appFontSize(16)
          color: Style.accentOrange
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1

          Text {
            text: "Hyprland'e uygulanmamış pencere kuralı değişiklikleri var"
            font.family: Style.fontText
            font.pixelSize: Config.appFontSize(12)
            font.weight: Font.DemiBold
            color: Style.textPrimary
          }

          Text {
            visible: Config.settingsAppShowSubtitles
            text: "Değişiklikler diske kaydedildi; geçerli olması için Hyprland'i yenileyin."
            font.family: Style.fontText
            font.pixelSize: Config.appFontSize(11)
            color: Style.textMuted
          }
        }

        SettingsButton {
          text: "Hyprland'e Uygula"
          iconText: "󰑓"
          isAccent: true
          onClicked: {
            if (root.ipc) {
              root.ipc.applyWindowRules()
              root.notifyToast("Tüm pencere kuralları Hyprland'e uygulandı.", false)
            }
          }
        }
      }
    }

    // -----------------------------------------------------------------------
    // VIEW A: FULL-WIDTH RULE EDITOR
    // -----------------------------------------------------------------------
    WindowRuleEditor {
      id: ruleEditor
      visible: root.editingMode
      Layout.fillWidth: true
      ipc: root.ipc

      onCancelRequested: {
        root.editingMode = false
        root.contentY = 0
      }

      onSaveRequested: ruleObj => {
        if (!root.ipc) return
        root.ipc.saveWindowRule(ruleObj, root.autoApplyEnabled)
        root.editingMode = false
        root.contentY = 0
        root.notifyToast(
          root.autoApplyEnabled
            ? ("\"" + ruleObj.name + "\" kaydedildi ve Hyprland'e uygulandı.")
            : ("\"" + ruleObj.name + "\" kaydedildi. Uygulamak için üstteki düğmeyi kullanın."),
          false
        )
      }

      onNotifyToast: (msg, isErr) => root.notifyToast(msg, isErr)
    }

    // -----------------------------------------------------------------------
    // VIEW B: RULE LIST + TOOLBAR + TEMPLATES
    // -----------------------------------------------------------------------
    ColumnLayout {
      visible: !root.editingMode
      Layout.fillWidth: true
      spacing: 16

      // Action Toolbar
      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        // Search input
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: Math.max(34, Config.appRowHeight(34))
          radius: 8
          color: Style.appCard
          border.color: ruleSearchInput.activeFocus ? Style.accent : Style.appBorder
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 7

            Text {
              text: "󰍉"
              font.pixelSize: Config.appFontSize(13)
              color: ruleSearchInput.activeFocus ? Style.accent : Style.textMuted
            }

              TextInput {
                id: ruleSearchInput
                Layout.fillWidth: true
                Layout.fillHeight: true
                verticalAlignment: TextInput.AlignVCenter
                color: Style.textPrimary
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(12)
                clip: true
                selectByMouse: true
                Component.onCompleted: text = root.searchQuery
                onTextEdited: root.searchQuery = text

                Text {
                  anchors.fill: parent
                  verticalAlignment: Text.AlignVCenter
                  text: "Kural, sınıf veya başlık ara..."
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(12)
                  color: Style.textMuted
                  visible: ruleSearchInput.text.length === 0
                }
              }

              Text {
                visible: root.searchQuery.length > 0
                text: "󰅖"
                font.pixelSize: Config.appFontSize(11)
                color: Style.textMuted
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.searchQuery = ""
                    ruleSearchInput.text = ""
                  }
                }
              }
          }
        }

        SettingsButton {
          text: root.showTemplates ? "Şablonları Gizle" : "Şablondan Ekle"
          iconText: "󰙵"
          onClicked: root.showTemplates = !root.showTemplates
        }

        SettingsButton {
          text: "Yeni Kural"
          iconText: "󰐕"
          isAccent: true
          onClicked: root.openNewRule(null)
        }
      }

      // Filter Pills & Mode Status Summary Row
      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        RowLayout {
          spacing: 5
          Repeater {
            model: root.filterTabs
            delegate: Rectangle {
              required property var modelData
              readonly property bool isSel: root.statusFilter === modelData.id
              implicitWidth: fltLbl.implicitWidth + 18
              implicitHeight: Math.max(26, Config.appFontSize(11) + 12)
              radius: 13
              color: isSel ? Qt.alpha(Style.accent, 0.18) : (fltMa.containsMouse ? Style.surfaceHover : Style.appCard)
              border.color: isSel ? Style.accent : Style.appBorder
              border.width: 1

              Text {
                id: fltLbl
                anchors.centerIn: parent
                text: modelData.label
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(11)
                font.weight: isSel ? Font.DemiBold : Font.Normal
                color: isSel ? Style.accent : Style.textSecondary
              }

              MouseArea {
                id: fltMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.statusFilter = modelData.id
              }
            }
          }
        }

        Item { Layout.fillWidth: true }

        // Apply mode pill indicator
        Rectangle {
          implicitWidth: modePillRow.implicitWidth + 16
          implicitHeight: Math.max(24, Config.appFontSize(10) + 12)
          radius: 12
          color: Style.appCard
          border.color: Style.appBorder
          border.width: 1

          RowLayout {
            id: modePillRow
            anchors.centerIn: parent
            spacing: 5

            Text {
              text: root.autoApplyEnabled ? "󱐋" : "󰑓"
              font.pixelSize: Config.appFontSize(11)
              color: root.autoApplyEnabled ? Style.accentGreen : Style.accentOrange
            }

            Text {
              text: root.autoApplyEnabled ? "Anında Uygulama" : "Manuel Uygulama"
              font.family: Style.fontText
              font.pixelSize: Config.appFontSize(10)
              color: Style.textSecondary
            }
          }
        }

        Text {
          text: root.allRules.length + " kural"
          font.family: Style.fontText
          font.pixelSize: Config.appFontSize(11)
          color: Style.textMuted
        }
      }

      // ---------------------------------------------------------------------
      // Built-In Template Gallery (Collapsible via Toolbar Button)
      // ---------------------------------------------------------------------
      ColumnLayout {
        visible: root.showTemplates
        Layout.fillWidth: true
        spacing: 8

        SettingsSectionHeader { titleText: "Hazır Şablonlar (Tek Tıkla Başla)" }

        GridLayout {
          Layout.fillWidth: true
          columns: 2
          columnSpacing: 10
          rowSpacing: 10

          Repeater {
            model: root.templates
            delegate: Rectangle {
              required property var modelData
              Layout.fillWidth: true
              implicitHeight: tplCol.implicitHeight + 22
              radius: 10
              color: tplMa.containsMouse ? Style.surfaceHover : Style.appCard
              border.color: tplMa.containsMouse ? Style.accent : Style.appBorder
              border.width: 1

              Behavior on color { ColorAnimation { duration: 120 } }
              Behavior on border.color { ColorAnimation { duration: 120 } }

              ColumnLayout {
                id: tplCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4

                RowLayout {
                  Layout.fillWidth: true
                  spacing: 8

                  Text {
                    text: modelData.icon || "󰖯"
                    font.pixelSize: Config.appFontSize(15)
                    color: Style.accent
                  }

                  Text {
                    text: modelData.name || ""
                    font.family: Style.fontText
                    font.pixelSize: Config.appFontSize(12)
                    font.weight: Font.DemiBold
                    color: Style.textPrimary
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                  }

                  Text {
                    text: "+"
                    font.pixelSize: Config.appFontSize(14)
                    font.weight: Font.Bold
                    color: Style.accent
                  }
                }

                Text {
                  text: modelData.description || ""
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(11)
                  color: Style.textMuted
                  wrapMode: Text.WordWrap
                  Layout.fillWidth: true
                }
              }

              MouseArea {
                id: tplMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openNewRule(modelData.rule)
              }
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // Rules List
      // ---------------------------------------------------------------------
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 8

        SettingsSectionHeader {
          titleText: root.isFiltered
            ? ("Eşleşen Kurallar (" + root.filteredRules.length + ")")
            : "Tanımlı Pencere Kuralları (Yukarıdan Aşağı Öncelik Sırası)"
        }

        // Empty State Card
        SettingsCard {
          visible: root.filteredRules.length === 0
          Item {
            Layout.fillWidth: true
            implicitHeight: 92

            ColumnLayout {
              anchors.centerIn: parent
              spacing: 6

              Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.allRules.length === 0 ? "Henüz pencere kuralı tanımlanmamış" : "Aramayla eşleşen kural bulunamadı"
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(13)
                font.weight: Font.Medium
                color: Style.textSecondary
              }

              Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.allRules.length === 0
                  ? "Sağ üstteki 'Yeni Kural' veya 'Şablondan Ekle' düğmesiyle ilk kuralınızı oluşturun."
                  : "Farklı bir anahtar kelime deneyin veya filtreyi temizleyin."
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(11)
                color: Style.textMuted
              }
            }
          }
        }

        // Rule Cards Repeater
        Repeater {
          model: root.filteredRules

          delegate: Rectangle {
            id: ruleCard
            required property var modelData
            required property int index

            readonly property var matchParts: root.summarizeMatch(modelData)
            readonly property var effectPills: root.summarizeEffects(modelData)

            Layout.fillWidth: true
            implicitHeight: cardInner.implicitHeight + (Config.appSpace(12) * 2)
            radius: 10
            color: Style.appCard
            border.color: cardHover.containsMouse ? Style.borderHover : Style.appBorder
            border.width: 1
            opacity: modelData.enabled ? 1.0 : 0.68

            Behavior on opacity { NumberAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 120 } }

            MouseArea {
              id: cardHover
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.NoButton
            }

            ColumnLayout {
              id: cardInner
              anchors.fill: parent
              anchors.leftMargin: 14
              anchors.rightMargin: 14
              anchors.topMargin: Config.appSpace(12)
              anchors.bottomMargin: Config.appSpace(12)
              spacing: 8

              // Top Row: Priority Badge + Name + Action Icons + Toggle
              RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Priority number pill
                Rectangle {
                  implicitWidth: Math.max(24, prioTxt.implicitWidth + 10)
                  implicitHeight: 22
                  radius: 6
                  color: Qt.alpha(Style.accent, modelData.enabled ? 0.14 : 0.06)
                  border.color: Qt.alpha(Style.accent, 0.25)
                  border.width: 1

                  Text {
                    id: prioTxt
                    anchors.centerIn: parent
                    text: "#" + (index + 1)
                    font.family: Style.fontDisplay
                    font.pixelSize: Config.appFontSize(10)
                    font.weight: Font.DemiBold
                    color: modelData.enabled ? Style.accent : Style.textMuted
                  }
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 1

                  Text {
                    text: modelData.name || "İsimsiz Kural"
                    font.family: Style.fontText
                    font.pixelSize: Config.appFontSize(13)
                    font.weight: Font.DemiBold
                    color: Style.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    visible: Config.settingsAppShowSubtitles && (modelData.description || "").length > 0
                    text: modelData.description || ""
                    font.family: Style.fontText
                    font.pixelSize: Config.appFontSize(11)
                    color: Style.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }
                }

                // Priority Up/Down Buttons (when unfiltered)
                RowLayout {
                  visible: !root.isFiltered && root.allRules.length > 1
                  spacing: 2

                  Rectangle {
                    width: 26; height: 26; radius: 6
                    color: upMa.containsMouse && index > 0 ? Style.surfaceHover : "transparent"
                    opacity: index > 0 ? 1.0 : 0.3
                    Text { anchors.centerIn: parent; text: "󰁝"; font.pixelSize: Config.appFontSize(13); color: Style.textSecondary }
                    MouseArea {
                      id: upMa; anchors.fill: parent; hoverEnabled: true
                      cursorShape: index > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                      onClicked: if (index > 0) root.moveRule(index, -1)
                    }
                  }

                  Rectangle {
                    width: 26; height: 26; radius: 6
                    color: dnMa.containsMouse && index < root.allRules.length - 1 ? Style.surfaceHover : "transparent"
                    opacity: index < root.allRules.length - 1 ? 1.0 : 0.3
                    Text { anchors.centerIn: parent; text: "󰁅"; font.pixelSize: Config.appFontSize(13); color: Style.textSecondary }
                    MouseArea {
                      id: dnMa; anchors.fill: parent; hoverEnabled: true
                      cursorShape: index < root.allRules.length - 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                      onClicked: if (index < root.allRules.length - 1) root.moveRule(index, 1)
                    }
                  }
                }

                // Edit
                Rectangle {
                  width: 28; height: 28; radius: 7
                  color: editMa.containsMouse ? Style.surfaceHover : "transparent"
                  Text { anchors.centerIn: parent; text: "󰏫"; font.pixelSize: Config.appFontSize(13); color: editMa.containsMouse ? Style.accent : Style.textSecondary }
                  MouseArea {
                    id: editMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.openEditRule(modelData)
                  }
                }

                // Duplicate
                Rectangle {
                  width: 28; height: 28; radius: 7
                  color: dupMa.containsMouse ? Style.surfaceHover : "transparent"
                  Text { anchors.centerIn: parent; text: "󰆏"; font.pixelSize: Config.appFontSize(13); color: Style.textSecondary }
                  MouseArea {
                    id: dupMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (root.ipc) {
                        root.ipc.duplicateWindowRule(modelData.id, root.autoApplyEnabled)
                        root.notifyToast("Kural kopyalandı.", false)
                      }
                    }
                  }
                }

                // Delete
                Rectangle {
                  width: 28; height: 28; radius: 7
                  color: delMa.containsMouse ? Qt.alpha(Style.accentRed, 0.16) : "transparent"
                  Text { anchors.centerIn: parent; text: "󰆴"; font.pixelSize: Config.appFontSize(13); color: delMa.containsMouse ? Style.accentRed : Style.textMuted }
                  MouseArea {
                    id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (root.ipc) {
                        root.ipc.deleteWindowRule(modelData.id, root.autoApplyEnabled)
                        root.notifyToast("\"" + (modelData.name || "Kural") + "\" silindi.", false)
                      }
                    }
                  }
                }

                SettingsToggle {
                  checked: !!modelData.enabled
                  onToggled: isChecked => {
                    if (root.ipc) {
                      root.ipc.toggleWindowRule(modelData.id, isChecked, root.autoApplyEnabled)
                    }
                  }
                }
              }

              // Middle Row: Match Criteria Badges
              Flow {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                  model: ruleCard.matchParts
                  delegate: Rectangle {
                    required property string modelData
                    implicitWidth: Math.min(340, mBadgeTxt.implicitWidth + 14)
                    implicitHeight: Math.max(22, Config.appFontSize(10) + 10)
                    radius: 6
                    color: Style.appBackground
                    border.color: Style.appBorder
                    border.width: 1

                    Text {
                      id: mBadgeTxt
                      anchors.centerIn: parent
                      width: Math.min(326, implicitWidth)
                      text: modelData
                      font.family: "JetBrainsMono Nerd Font, monospace"
                      font.pixelSize: Config.appFontSize(10)
                      color: Style.textSecondary
                      elide: Text.ElideRight
                    }
                  }
                }
              }

              // Bottom Row: Active Effect Pills
              Flow {
                visible: ruleCard.effectPills.length > 0
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                  model: ruleCard.effectPills
                  delegate: Rectangle {
                    required property string modelData
                    implicitWidth: ePillTxt.implicitWidth + 14
                    implicitHeight: Math.max(20, Config.appFontSize(10) + 9)
                    radius: 10
                    color: Qt.alpha(Style.accent, 0.12)

                    Text {
                      id: ePillTxt
                      anchors.centerIn: parent
                      text: modelData
                      font.family: Style.fontText
                      font.pixelSize: Config.appFontSize(10)
                      font.weight: Font.Medium
                      color: Style.accent
                    }
                  }
                }
              }
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // Generated Lua Output Inspector (Collapsible)
      // ---------------------------------------------------------------------
      SettingsCollapsibleSection {
        title: "Üretilen Hyprland Lua Dosyası (generated_window_rules.lua)"
        subtitle: "Tüm aktif/pasif kurallardan sentezlenen nihai Hyprland 0.57.2 Lua çıktısı"
        iconText: "󰢱"
        expanded: false

        Item {
          Layout.fillWidth: true
          implicitHeight: fullLuaCol.implicitHeight + 24

          ColumnLayout {
            id: fullLuaCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Rectangle {
              Layout.fillWidth: true
              implicitHeight: fullLuaTxt.implicitHeight + 20
              radius: 8
              color: Style.appBackground
              border.color: Style.appBorder
              border.width: 1

              Text {
                id: fullLuaTxt
                anchors.fill: parent
                anchors.margins: 10
                text: root.fullGeneratedLua.length > 0 ? root.fullGeneratedLua : "-- Yükleniyor..."
                font.family: "JetBrainsMono Nerd Font, monospace"
                font.pixelSize: Config.appFontSize(11)
                color: Style.textPrimary
                wrapMode: Text.WrapAnywhere
              }
            }

            RowLayout {
              Layout.fillWidth: true
              spacing: 8

              Text {
                text: "Kaynak: ~/.config/ogsShell/window_rules.json"
                font.family: Style.fontText
                font.pixelSize: Config.appFontSize(10)
                color: Style.textMuted
                Layout.fillWidth: true
              }

              SettingsButton {
                text: "Hyprland'i Şimdi Yenile"
                iconText: "󰑓"
                onClicked: {
                  if (root.ipc) {
                    root.ipc.applyWindowRules()
                    root.notifyToast("Hyprland pencere kuralları yeniden yüklendi.", false)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
