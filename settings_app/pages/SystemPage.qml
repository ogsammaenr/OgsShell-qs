import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../theme"
import "../backend"
import "../components"

Flickable {
  id: root

  property var ipc: null
  signal notifyToast(string msg, bool isErr)

  readonly property var kb: (ipc && ipc.keyboardLayout) ? ipc.keyboardLayout : ({ "current_keymap": "Turkish", "current_short_code": "TR" })
  readonly property var currencyTargets: ["TRY", "USD", "EUR", "GBP"]
  readonly property var weatherIntervals: [15, 30, 60, 120]

  Process { id: shellActionProc }

  function runOgsshell(arg) {
    shellActionProc.running = false
    shellActionProc.command = ["ogsshell", arg]
    shellActionProc.running = true
  }

  function refreshState() {
    if (ipc) ipc.requestKeyboardLayout()
  }

  onIpcChanged: refreshState()
  Component.onCompleted: refreshState()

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

    // 1. Keyboard Layout
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Klavye Düzeni"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰌌"
          iconColor: Style.accent
          title: root.kb.current_keymap || "Türkçe"
          subtitle: "Aktif kısa kod: " + ((root.kb.current_short_code || "TR").toUpperCase())
          showDivider: false

          SettingsButton {
            text: "Sonraki Dile Geç"
            iconText: "󰗊"
            isAccent: true
            onClicked: {
              if (root.ipc) {
                root.ipc.switchKeyboardLayout("next")
                root.notifyToast("Klavye düzeni değiştirildi.", false)
              }
            }
          }
        }
      }
    }

    // 2. Currency Converter (Launcher Engine)
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Başlatıcı Döviz Çevirici"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰠓"
          title: "Otomatik Kur Çevirici"
          subtitle: "Uygulama başlatıcıda '100 usd' gibi ifadeleri anında çevirir."
          showDivider: true

          SettingsToggle {
            checked: Config.currencyEnabled
            onToggled: isChecked => {
              Config.saveConfig({ "currency": { "enabled": isChecked } })
              root.notifyToast("Döviz çevirici ayarı güncellendi.", false)
            }
          }
        }

        SettingsRow {
          visible: Config.currencyEnabled
          iconText: "󰄬"
          title: "Varsayılan Hedef Para Birimi"
          subtitle: "Hedef belirtilmediğinde çevrilecek para birimi."
          showDivider: true

          RowLayout {
            spacing: 4

            Repeater {
              model: root.currencyTargets
              delegate: Rectangle {
                required property string modelData
                readonly property bool isSel: Config.currencyDefaultTarget === modelData
                width: 44
                height: 26
                radius: 6
                color: isSel ? Qt.alpha(Style.accent, 0.16) : (cMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                border.color: isSel ? Style.accent : Style.appBorder
                border.width: 1

                Text {
                  anchors.centerIn: parent
                  text: modelData
                  font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: isSel ? Font.DemiBold : Font.Normal
                  color: isSel ? Style.accent : Style.textSecondary
                }

                MouseArea {
                  id: cMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Config.saveConfig({ "currency": { "default_target": modelData } })
                    if (root.ipc) root.ipc.sendAction("reload_currency_config", {})
                    root.notifyToast("Varsayılan kur: " + modelData, false)
                  }
                }
              }
            }
          }
        }

        SettingsRow {
          visible: Config.currencyEnabled
          iconText: "󰑐"
          title: "Kurları Şimdi Eşitle"
          subtitle: "Güncel döviz ve kripto kurlarını anında yeniler."
          showDivider: false

          SettingsButton {
            text: "Güncelle"
            iconText: "󰑐"
            onClicked: {
              if (root.ipc) {
                root.ipc.sendAction("sync_currency_rates", {})
                root.notifyToast("Döviz kurları güncelleniyor...", false)
              }
            }
          }
        }
      }
    }

    // 2.5. Weather Service & Smart Alerts
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Hava Durumu Servisi"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰖕"
          iconColor: Style.accentYellow
          title: "Otomatik Hava Durumu Senkronizasyonu"
          subtitle: "Go arka plan servisi ile Open-Meteo ve Hava Kalitesi (AQI) verilerini güncel tutar."
          showDivider: true

          SettingsToggle {
            checked: Config.weatherEnabled
            onToggled: isChecked => {
              Config.saveConfig({ "weather": { "enabled": isChecked } })
              if (root.ipc) root.ipc.sendAction("reload_weather_config", {})
              root.notifyToast("Hava durumu arka plan servisi " + (isChecked ? "açıldı." : "kapatıldı."), false)
            }
          }
        }

        SettingsRow {
          visible: Config.weatherEnabled
          iconText: "󰙾"
          iconColor: Style.accentCyan
          title: "Akıllı Yağmur & Fırtına Bildirimleri"
          subtitle: "Önümüzdeki 1–2 saat içinde yağış veya fırtına yaklaşırken Dynamic Island uyarısı gösterir."
          showDivider: true

          SettingsToggle {
            checked: Config.weatherAlertsEnabled
            onToggled: isChecked => {
              Config.saveConfig({ "weather": { "alerts_enabled": isChecked } })
              if (root.ipc) root.ipc.sendAction("reload_weather_config", {})
              root.notifyToast("Akıllı hava durumu uyarıları " + (isChecked ? "etkinleştirildi." : "kapatıldı."), false)
            }
          }
        }

        SettingsRow {
          visible: Config.weatherEnabled
          iconText: "󰔄"
          title: "Sıcaklık Birimi"
          subtitle: "Hava durumu kartları, uygulama ve kilit ekranında kullanılacak sıcaklık birimi."
          showDivider: true

          RowLayout {
            spacing: 4

            Repeater {
              model: [
                { "id": "celsius",    "label": "°C" },
                { "id": "fahrenheit", "label": "°F" }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool isSel: Config.weatherUnit === modelData.id
                width: 44
                height: 26
                radius: 6
                color: isSel ? Qt.alpha(Style.accent, 0.16) : (wuMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                border.color: isSel ? Style.accent : Style.appBorder
                border.width: 1

                Text {
                  anchors.centerIn: parent
                  text: modelData.label
                  font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: isSel ? Font.DemiBold : Font.Normal
                  color: isSel ? Style.accent : Style.textSecondary
                }

                MouseArea {
                  id: wuMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Config.saveConfig({ "weather": { "unit": modelData.id } })
                    if (root.ipc) root.ipc.sendAction("reload_weather_config", {})
                    root.notifyToast("Sıcaklık birimi: " + modelData.label, false)
                  }
                }
              }
            }
          }
        }

        SettingsRow {
          visible: Config.weatherEnabled
          iconText: "󰖝"
          title: "Rüzgar Hızı Birimi"
          subtitle: "Rüzgar ölçümleri için gösterim birimi."
          showDivider: true

          RowLayout {
            spacing: 4

            Repeater {
              model: [
                { "id": "kmh", "label": "km/s" },
                { "id": "ms",  "label": "m/s" }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool isSel: Config.weatherWindUnit === modelData.id
                width: 52
                height: 26
                radius: 6
                color: isSel ? Qt.alpha(Style.accent, 0.16) : (wwMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                border.color: isSel ? Style.accent : Style.appBorder
                border.width: 1

                Text {
                  anchors.centerIn: parent
                  text: modelData.label
                  font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: isSel ? Font.DemiBold : Font.Normal
                  color: isSel ? Style.accent : Style.textSecondary
                }

                MouseArea {
                  id: wwMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Config.saveConfig({ "weather": { "wind_unit": modelData.id } })
                    if (root.ipc) root.ipc.sendAction("reload_weather_config", {})
                    root.notifyToast("Rüzgar birimi: " + modelData.label, false)
                  }
                }
              }
            }
          }
        }

        SettingsRow {
          visible: Config.weatherEnabled
          iconText: "󰥔"
          title: "Arka Plan Yenileme Aralığı"
          subtitle: "Hava durumunun otomatik olarak güncellenme sıklığı (varsayılan: 30 dk)."
          showDivider: true

          RowLayout {
            spacing: 4

            Repeater {
              model: root.weatherIntervals
              delegate: Rectangle {
                required property int modelData
                readonly property bool isSel: Config.weatherSyncIntervalMin === modelData
                width: 48
                height: 26
                radius: 6
                color: isSel ? Qt.alpha(Style.accent, 0.16) : (wiMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                border.color: isSel ? Style.accent : Style.appBorder
                border.width: 1

                Text {
                  anchors.centerIn: parent
                  text: modelData + " dk"
                  font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: isSel ? Font.DemiBold : Font.Normal
                  color: isSel ? Style.accent : Style.textSecondary
                }

                MouseArea {
                  id: wiMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Config.saveConfig({ "weather": { "sync_interval_min": modelData } })
                    if (root.ipc) root.ipc.sendAction("reload_weather_config", {})
                    root.notifyToast("Yenileme aralığı: " + modelData + " dakika", false)
                  }
                }
              }
            }
          }
        }

        SettingsRow {
          visible: Config.weatherEnabled
          iconText: "󰑐"
          title: "Konum ve Veri Güncelleme"
          subtitle: "Hava durumunu anında yenileyin veya IP üzerinden konumu yeniden tespit edin."
          showDivider: false

          RowLayout {
            spacing: 6

            SettingsButton {
              text: "IP Konum"
              iconText: "󰆤"
              onClicked: {
                if (root.ipc) {
                  root.ipc.sendAction("detect_weather_location", {})
                  root.notifyToast("IP konumu tespit ediliyor...", false)
                }
              }
            }

            SettingsButton {
              text: "Güncelle"
              iconText: "󰑐"
              isAccent: true
              onClicked: {
                if (root.ipc) {
                  root.ipc.sendAction("refresh_weather", {})
                  root.notifyToast("Hava durumu güncelleniyor...", false)
                }
              }
            }
          }
        }
      }
    }

    // 2.6. Color Picker (hyprpicker)
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "Renk Seçici (hyprpicker)"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰈊"
          iconColor: Style.accent
          title: "Varsayılan Kopyalama Formatı"
          subtitle: "Ekrandan renk seçildiğinde panoya kopyalanacak varsayılan renk kodu formatı."
          showDivider: true

          RowLayout {
            spacing: 4

            Repeater {
              model: [
                { id: "hex",   label: "HEX" },
                { id: "rgb",   label: "RGB" },
                { id: "hsl",   label: "HSL" },
                { id: "oklch", label: "OKLCH" }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool isSel: Config.colorPickerDefaultFormat === modelData.id
                width: 54
                height: 26
                radius: 6
                color: isSel ? Qt.alpha(Style.accent, 0.16) : (cpFmtMouse.containsMouse ? Style.surfaceHover : Style.appBackground)
                border.color: isSel ? Style.accent : Style.appBorder
                border.width: 1

                Text {
                  anchors.centerIn: parent
                  text: modelData.label
                  font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: isSel ? Font.DemiBold : Font.Normal
                  color: isSel ? Style.accent : Style.textSecondary
                }

                MouseArea {
                  id: cpFmtMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Config.saveConfig({ "color_picker": { "default_format": modelData.id } })
                    if (root.ipc) root.ipc.sendAction("reload_color_picker_config", {})
                    root.notifyToast("Varsayılan renk formatı: " + modelData.label, false)
                  }
                }
              }
            }
          }
        }

        SettingsRow {
          iconText: "󰬴"
          title: "Küçük Harf HEX Kodları"
          subtitle: "Açıkken #a7c080, kapalıyken #A7C080 biçiminde kopyalar ve listeler."
          showDivider: true

          SettingsToggle {
            checked: Config.colorPickerLowercaseHex
            onToggled: val => {
              Config.saveConfig({ "color_picker": { "lowercase_hex": val } })
              if (root.ipc) root.ipc.sendAction("reload_color_picker_config", {})
              root.notifyToast(val ? "HEX kodları küçük harf oldu" : "HEX kodları büyük harf oldu", false)
            }
          }
        }

        SettingsSliderRow {
          iconText: "󰍉"
          title: "Büyüteç Yakınlaştırma Ölçeği"
          subtitle: "hyprpicker piksel büyütecinin yakınlaştırma katsayısı (-s 1–10)."
          value: Config.colorPickerZoomScale
          minValue: 1
          maxValue: 10
          step: 1
          unit: "×"
          showDivider: true
          onValueModified: val => {
            Config.saveConfig({ "color_picker": { "zoom_scale": Math.round(val) } })
            if (root.ipc) root.ipc.sendAction("reload_color_picker_config", {})
          }
        }

        SettingsSliderRow {
          iconText: "󰞌"
          title: "Büyüteç Lens Yarıçapı"
          subtitle: "hyprpicker dairesel büyütecinin piksel cinsinden yarıçapı (-u 40–240)."
          value: Config.colorPickerLensRadius
          minValue: 40
          maxValue: 240
          step: 10
          unit: "px"
          showDivider: true
          onValueModified: val => {
            Config.saveConfig({ "color_picker": { "lens_radius": Math.round(val) } })
            if (root.ipc) root.ipc.sendAction("reload_color_picker_config", {})
          }
        }

        SettingsRow {
          iconText: "󰍹"
          title: "Pasif Monitörleri Dondur (-r)"
          subtitle: "Çoklu monitör kurulumlarında odak dışı ekranlarda da renk seçimini dondurarak etkinleştirir."
          showDivider: true

          SettingsToggle {
            checked: Config.colorPickerRenderInactive
            onToggled: val => {
              Config.saveConfig({ "color_picker": { "render_inactive": val } })
              if (root.ipc) root.ipc.sendAction("reload_color_picker_config", {})
              root.notifyToast(val ? "Pasif monitörler dondurulacak" : "Yalnızca aktif monitör dondurulacak", false)
            }
          }
        }

        SettingsSliderRow {
          iconText: "󰋚"
          title: "Maksimum Renk Geçmişi Limiti"
          subtitle: "Kaydedilecek son seçilen renk sayısı (favori renkler asla silinmez)."
          value: Config.colorPickerMaxHistory
          minValue: 10
          maxValue: 100
          step: 5
          unit: "renk"
          showDivider: true
          onValueModified: val => {
            Config.saveConfig({ "color_picker": { "max_history": Math.round(val) } })
            if (root.ipc) root.ipc.sendAction("reload_color_picker_config", {})
          }
        }

        SettingsRow {
          iconText: "󰏘"
          title: "Hızlı Test & Geçmiş Paneli"
          subtitle: "Renk seçiciyi hemen deneyin veya Dynamic Island'da renk geçmişini açın."
          showDivider: false

          RowLayout {
            spacing: 6

            SettingsButton {
              text: "Geçmişi Aç"
              iconText: "󰋚"
              onClicked: {
                if (root.ipc) root.ipc.sendAction("toggle_color_picker", {})
              }
            }

            SettingsButton {
              text: "Renk Seç"
              iconText: "󰈊"
              isAccent: true
              onClicked: {
                if (root.ipc) root.ipc.sendAction("pick_color", {})
              }
            }
          }
        }
      }
    }

    // 3. System Overview & Quick Actions
    ColumnLayout {
      Layout.fillWidth: true
      spacing: 8

      SettingsSectionHeader {
        titleText: "ogsShell Hakkında"
      }

      SettingsCard {
        SettingsRow {
          iconText: "󰣇"
          iconColor: Style.accent
          title: "ogsShell-qs"
          subtitle: "Hyprland + Quickshell QML + Go IPC Daemon"
          showDivider: true

          SettingsButton {
            text: "Kabuğu Yeniden Yükle"
            iconText: "󰑐"
            onClicked: {
              root.runOgsshell("reload")
              root.notifyToast("ogsShell yeniden yükleniyor...", false)
            }
          }
        }

        SettingsRow {
          iconText: "󰌾"
          title: "Konfigürasyon Dizini"
          subtitle: "~/.config/ogsShell/config.json"
          showDivider: false

          SettingsButton {
            text: "Ekranı Kilitle"
            iconText: "󰌾"
            onClicked: {
              if (root.ipc) root.ipc.sendAction("open_app", { "app": "lock" })
            }
          }
        }
      }
    }
  }
}
