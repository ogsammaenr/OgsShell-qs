import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../theme"
import "../backend"
import "../components"

Flickable {
  id: root

  property var ipc: null
  signal notifyToast(string msg, bool isErr)

  readonly property int currentScalePercent: Math.round(Config.settingsAppFontScale * 100)

  readonly property var fontScalePresets: [
    { "label": "Küçük", "percent": 90, "scale": 0.90 },
    { "label": "Standart", "percent": 100, "scale": 1.00 },
    { "label": "Büyük", "percent": 115, "scale": 1.15 },
    { "label": "Çok Büyük", "percent": 125, "scale": 1.25 }
  ]

  readonly property var densityTabs: [
    { "id": "compact", "label": "Sıkı", "icon": "󰘖" },
    { "id": "comfortable", "label": "Dengeli", "icon": "󰕮" },
    { "id": "spacious", "label": "Geniş", "icon": "󰘕" }
  ]

  readonly property var rulesApplyModeTabs: [
    { "id": "auto", "label": "Anında Uygula", "icon": "󱐋" },
    { "id": "manual", "label": "Manuel Uygula", "icon": "󰑓" }
  ]

  readonly property var windowSizePresets: [
    { "label": "Kompakt", "w": 900, "h": 620 },
    { "label": "Standart", "w": 980, "h": 680 },
    { "label": "Geniş", "w": 1140, "h": 760 }
  ]

  function saveAppPref(patch) {
    Config.saveConfig({ "settings_app": patch })
  }

  function resetAppDefaults() {
    Config.saveConfig({
      "settings_app": {
        "font_scale": 1.0,
        "density": "comfortable",
        "sidebar_width": 244,
        "window_radius": 12,
        "window_width": 980,
        "window_height": 680,
        "show_search": true,
        "show_status_card": true,
        "show_subtitles": true,
        "remember_last_page": true,
        "last_page": "app_settings",
        "window_rules_apply_mode": "auto"
      }
    })
    root.notifyToast("Uygulama ayarları varsayılana sıfırlandı.", false)
  }

  contentWidth: width
  contentHeight: mainCol.implicitHeight + 48
  boundsBehavior: Flickable.StopAtBounds
  acceptedButtons: Qt.NoButton
  clip: true

  ScrollBar.vertical: ScrollBar {
    policy: ScrollBar.AsNeeded
    width: 6
  }

  ColumnLayout {
    id: mainCol
    width: parent.width - 48
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    anchors.topMargin: 22
    spacing: 20

    // =========================================================================
    // 1. Live Typography & Density Preview Card
    // =========================================================================
    SettingsCard {
      innerPadding: Config.appSpace(14)
      spacing: Config.appSpace(10)

      RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Rectangle {
          Layout.preferredWidth: Math.max(36, Config.appFontSize(36))
          Layout.preferredHeight: Math.max(36, Config.appFontSize(36))
          radius: 10
          color: Qt.alpha(Style.accent, 0.14)
          border.color: Qt.alpha(Style.accent, 0.28)
          border.width: 1

          Text {
            anchors.centerIn: parent
            text: "Aa"
            font.family: Style.fontDisplay
            font.pixelSize: Config.appFontSize(15)
            font.weight: Font.Bold
            color: Style.accent
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 2

          Text {
            text: "Canlı Yazı ve Yoğunluk Önizlemesi"
            font.family: Style.fontDisplay
            font.pixelSize: Config.appFontSize(14)
            font.weight: Font.DemiBold
            color: Style.textPrimary
            Layout.fillWidth: true
            elide: Text.ElideRight
          }

          Text {
            text: "Bu ayarlar yalnızca Sistem Ayarları penceresinin okunabilirliğini ve düzenini anında ölçekler."
            font.family: Style.fontText
            font.pixelSize: Config.appFontSize(11)
            color: Style.textMuted
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
          }
        }

        Rectangle {
          implicitWidth: scalePillText.implicitWidth + 16
          implicitHeight: Math.max(26, Config.appFontSize(12) + 14)
          radius: 8
          color: Qt.alpha(Style.accent, 0.14)
          border.color: Qt.alpha(Style.accent, 0.30)
          border.width: 1

          Text {
            id: scalePillText
            anchors.centerIn: parent
            text: "%" + root.currentScalePercent
            font.family: Style.fontDisplay
            font.pixelSize: Config.appFontSize(12)
            font.weight: Font.Bold
            color: Style.accent
          }
        }
      }
    }

    // =========================================================================
    // 2. Typography & Interface Scale
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Yazı Boyutu ve Yoğunluk"
      }

      SettingsCard {
        // Quick Scale Presets Row
        Item {
          Layout.fillWidth: true
          implicitHeight: presetCol.implicitHeight + (Config.appSpace(12) * 2)

          ColumnLayout {
            id: presetCol
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: Config.appSpace(12)
            anchors.bottomMargin: Config.appSpace(12)
            spacing: Config.appSpace(10)

            RowLayout {
              Layout.fillWidth: true
              spacing: 10

              Text {
                text: "󰛖"
                font.pixelSize: Config.appFontSize(15)
                color: Style.accent
                Layout.preferredWidth: Math.max(18, Config.appFontSize(18))
                horizontalAlignment: Text.AlignHCenter
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: "Hızlı Yazı Boyutu Seçimi"
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(13)
                  font.weight: Font.Medium
                  color: Style.textPrimary
                  Layout.fillWidth: true
                }

                Text {
                  visible: Config.settingsAppShowSubtitles
                  text: "Tek tıkla hazır metin ölçekleri arasında geçiş yapın."
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(11)
                  color: Style.textMuted
                  Layout.fillWidth: true
                }
              }
            }

            RowLayout {
              Layout.fillWidth: true
              spacing: 8

              Repeater {
                model: root.fontScalePresets

                delegate: Rectangle {
                  required property var modelData
                  readonly property bool isSel: root.currentScalePercent === modelData.percent

                  Layout.fillWidth: true
                  implicitHeight: Math.max(34, Config.appRowHeight(36))
                  radius: 8
                  color: isSel
                    ? Qt.alpha(Style.accent, 0.16)
                    : (presetMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                  border.color: isSel ? Style.accent : Style.appBorder
                  border.width: 1

                  Behavior on color { ColorAnimation { duration: 120 } }
                  Behavior on border.color { ColorAnimation { duration: 120 } }

                  RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                      text: modelData.label
                      font.family: Style.fontText
                      font.pixelSize: Config.appFontSize(12)
                      font.weight: isSel ? Font.DemiBold : Font.Medium
                      color: isSel ? Style.accent : Style.textPrimary
                    }

                    Text {
                      text: "%" + modelData.percent
                      font.family: Style.fontDisplay
                      font.pixelSize: Config.appFontSize(10)
                      color: isSel ? Style.accent : Style.textMuted
                    }
                  }

                  MouseArea {
                    id: presetMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.saveAppPref({ "font_scale": modelData.scale })
                      root.notifyToast("Yazı ölçeği %" + modelData.percent + " olarak ayarlandı.", false)
                    }
                  }
                }
              }
            }
          }

          Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 44
            anchors.rightMargin: 14
            height: 1
            color: Style.appBorder
            opacity: 0.7
          }
        }

        // Fine-Grained Font Scale Slider
        SettingsSliderRow {
          iconText: "󰬶"
          iconColor: Style.accent
          title: "Yazı Boyutu Ölçeği"
          subtitle: "Tüm başlık, satır, düğme ve menü metinlerini hassas biçimde büyütür veya küçültür."
          value: root.currentScalePercent
          minValue: 85
          maxValue: 135
          step: 5
          unit: "%"
          showDivider: true
          onValueModified: val => {
            root.saveAppPref({ "font_scale": Math.round(val) / 100.0 })
          }
        }

        // Interface Density Selector
        Item {
          Layout.fillWidth: true
          implicitHeight: densityCol.implicitHeight + (Config.appSpace(12) * 2)

          ColumnLayout {
            id: densityCol
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: Config.appSpace(12)
            anchors.bottomMargin: Config.appSpace(12)
            spacing: Config.appSpace(10)

            RowLayout {
              Layout.fillWidth: true
              spacing: 10

              Text {
                text: "󰕮"
                font.pixelSize: Config.appFontSize(15)
                color: Style.textSecondary
                Layout.preferredWidth: Math.max(18, Config.appFontSize(18))
                horizontalAlignment: Text.AlignHCenter
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: "Arayüz Yoğunluğu"
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(13)
                  font.weight: Font.Medium
                  color: Style.textPrimary
                  Layout.fillWidth: true
                }

                Text {
                  visible: Config.settingsAppShowSubtitles
                  text: "Kart içi satır yüksekliklerini ve boşluk ferahlığını belirler."
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(11)
                  color: Style.textMuted
                  Layout.fillWidth: true
                }
              }
            }

            SettingsSegmentedTabs {
              tabs: root.densityTabs
              activeId: Config.settingsAppDensity
              onTabSelected: tabId => {
                root.saveAppPref({ "density": tabId })
              }
            }
          }
        }
      }
    }

    // =========================================================================
    // 3. Sidebar & Window Geometry
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Kenar Çubuğu ve Pencere"
      }

      SettingsCard {
        SettingsSliderRow {
          iconText: "󰯌"
          iconColor: Style.textSecondary
          title: "Kenar Çubuğu Genişliği"
          subtitle: "Sol gezinme menüsünün genişliğini ayarlar (büyük yazı tipleri için önerilir)."
          value: Config.settingsAppSidebarWidth
          minValue: 200
          maxValue: 320
          step: 4
          unit: "px"
          showDivider: true
          onValueModified: val => {
            root.saveAppPref({ "sidebar_width": Math.round(val) })
          }
        }

        SettingsSliderRow {
          iconText: "󰗘"
          iconColor: Style.textSecondary
          title: "Pencere Köşe Yuvarlatması"
          subtitle: "Ayarlar penceresinin dış köşe yarıçapını canlı olarak değiştirir."
          value: Config.settingsAppWindowRadius
          minValue: 0
          maxValue: 24
          step: 2
          unit: "px"
          showDivider: false
          onValueModified: val => {
            root.saveAppPref({ "window_radius": Math.round(val) })
          }
        }
      }

      // Collapsible Default Window Size Settings
      SettingsCollapsibleSection {
        title: "Varsayılan Pencere Boyutu"
        subtitle: "Ayarlar uygulaması açıldığında kullanılacak başlangıç genişlik ve yüksekliği."
        iconText: "󰖯"
        expanded: false

        Item {
          Layout.fillWidth: true
          implicitHeight: sizePresetsRow.implicitHeight + (Config.appSpace(12) * 2)

          RowLayout {
            id: sizePresetsRow
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: Config.appSpace(12)
            anchors.bottomMargin: Config.appSpace(12)
            spacing: 8

            Repeater {
              model: root.windowSizePresets

              delegate: Rectangle {
                required property var modelData
                readonly property bool isSel: Config.settingsAppWindowWidth === modelData.w && Config.settingsAppWindowHeight === modelData.h

                Layout.fillWidth: true
                implicitHeight: Math.max(34, Config.appRowHeight(36))
                radius: 8
                color: isSel
                  ? Qt.alpha(Style.accent, 0.16)
                  : (szMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                border.color: isSel ? Style.accent : Style.appBorder
                border.width: 1

                RowLayout {
                  anchors.centerIn: parent
                  spacing: 6

                  Text {
                    text: modelData.label
                    font.family: Style.fontText
                    font.pixelSize: Config.appFontSize(12)
                    font.weight: isSel ? Font.DemiBold : Font.Medium
                    color: isSel ? Style.accent : Style.textPrimary
                  }

                  Text {
                    text: modelData.w + "×" + modelData.h
                    font.family: Style.fontDisplay
                    font.pixelSize: Config.appFontSize(10)
                    color: isSel ? Style.accent : Style.textMuted
                  }
                }

                MouseArea {
                  id: szMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.saveAppPref({ "window_width": modelData.w, "window_height": modelData.h })
                    root.notifyToast("Varsayılan boyut " + modelData.w + "×" + modelData.h + " px olarak kaydedildi.", false)
                  }
                }
              }
            }
          }

          Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 1
            color: Style.appBorder
            opacity: 0.7
          }
        }

        SettingsSliderRow {
          iconText: "󰩨"
          title: "Pencere Genişliği"
          value: Config.settingsAppWindowWidth
          minValue: 840
          maxValue: 1400
          step: 20
          unit: "px"
          showDivider: true
          onValueModified: val => {
            root.saveAppPref({ "window_width": Math.round(val) })
          }
        }

        SettingsSliderRow {
          iconText: "󰩩"
          title: "Pencere Yüksekliği"
          value: Config.settingsAppWindowHeight
          minValue: 560
          maxValue: 960
          step: 20
          unit: "px"
          showDivider: false
          onValueModified: val => {
            root.saveAppPref({ "window_height": Math.round(val) })
          }
        }
      }
    }

    // =========================================================================
    // 4. Visibility & Navigation Behavior
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Görünüm ve Gezinme"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰍉"
          title: "Anlık Arama Çubuğu"
          subtitle: "Sol kenar çubuğunun üst kısmında hızlı ayar arama kutusunu gösterir."
          showDivider: true

          SettingsToggle {
            checked: Config.settingsAppShowSearch
            onToggled: isChecked => {
              root.saveAppPref({ "show_search": isChecked })
            }
          }
        }

        SettingsRow {
          iconText: "󰏘"
          title: "Alt Tema ve Mod Özet Kartı"
          subtitle: "Kenar çubuğunun altında aktif tema ve Dynamic Notch/Island kartını gösterir."
          showDivider: true

          SettingsToggle {
            checked: Config.settingsAppShowStatusCard
            onToggled: isChecked => {
              root.saveAppPref({ "show_status_card": isChecked })
            }
          }
        }

        SettingsRow {
          iconText: "󰦨"
          title: "Açıklama Alt Metinleri"
          subtitle: "Ayar satırlarının altındaki yardımcı açıklamaları gizleyerek daha sade bir görünüm sunar."
          showDivider: true

          SettingsToggle {
            checked: Config.settingsAppShowSubtitles
            onToggled: isChecked => {
              root.saveAppPref({ "show_subtitles": isChecked })
            }
          }
        }

        SettingsRow {
          iconText: "󰋚"
          title: "Son Açık Sekmeyi Hatırla"
          subtitle: "Uygulama tekrar açıldığında en son kaldığınız ayar sayfasından devam eder."
          showDivider: false

          SettingsToggle {
            checked: Config.settingsAppRememberLastPage
            onToggled: isChecked => {
              root.saveAppPref({ "remember_last_page": isChecked })
            }
          }
        }
      }
    }

    // =========================================================================
    // 4.5. Hyprland Window Rules Apply Mode
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Hyprland Kural Uygulama Davranışı"
      }

      SettingsCard {
        Item {
          Layout.fillWidth: true
          implicitHeight: rulesApplyCol.implicitHeight + (Config.appSpace(12) * 2)

          ColumnLayout {
            id: rulesApplyCol
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: Config.appSpace(12)
            anchors.bottomMargin: Config.appSpace(12)
            spacing: Config.appSpace(10)

            RowLayout {
              Layout.fillWidth: true
              spacing: 10

              Text {
                text: Config.settingsAppWindowRulesAutoApply ? "󱐋" : "󰑓"
                font.pixelSize: Config.appFontSize(15)
                color: Style.accent
                Layout.preferredWidth: Math.max(18, Config.appFontSize(18))
                horizontalAlignment: Text.AlignHCenter
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: "Pencere Kuralları Uygulama Modu"
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(13)
                  font.weight: Font.Medium
                  color: Style.textPrimary
                  Layout.fillWidth: true
                }

                Text {
                  visible: Config.settingsAppShowSubtitles
                  text: Config.settingsAppWindowRulesAutoApply
                    ? "Anında: Aç/Kapa 0ms canlı uygulanır; kaydet/sil/sırala işlemleri Hyprland'i otomatik yeniler."
                    : "Manuel: Değişiklikler diske kaydedilir, üstteki 'Hyprland'e Uygula' düğmesine basınca tek seferde uygulanır."
                  font.family: Style.fontText
                  font.pixelSize: Config.appFontSize(11)
                  color: Style.textMuted
                  wrapMode: Text.WordWrap
                  Layout.fillWidth: true
                }
              }
            }

            SettingsSegmentedTabs {
              tabs: root.rulesApplyModeTabs
              activeId: Config.settingsAppWindowRulesApplyMode
              onTabSelected: tabId => {
                root.saveAppPref({ "window_rules_apply_mode": tabId })
                root.notifyToast(
                  tabId === "auto"
                    ? "Pencere kuralları artık anında uygulanacak."
                    : "Pencere kuralları artık manuel 'Uygula' düğmesiyle uygulanacak.",
                  false
                )
              }
            }
          }
        }
      }
    }

    // =========================================================================
    // 5. Reset App Preferences
    // =========================================================================
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Sıfırlama"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰑐"
          iconColor: Style.accentRed
          title: "Uygulama Ayarlarını Sıfırla"
          subtitle: "Yazı ölçeği, yoğunluk, kenar çubuğu ve görünüm tercihlerini varsayılan değerlere döndürür."
          showDivider: false

          SettingsButton {
            text: "Varsayılana Sıfırla"
            iconText: "󰑐"
            isDanger: true
            onClicked: root.resetAppDefaults()
          }
        }
      }
    }
  }
}
