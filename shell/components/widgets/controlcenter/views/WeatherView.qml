import QtQuick
import QtQuick.Layouts
import "../../../.."

Item {
  id: root

  property var ipc
  signal backRequested()

  property int currentTab: 0 // 0: Saatlik, 1: 7 Günlük, 2: Detaylar
  property bool showCityManager: false
  property bool isSearchingCities: false
  property int hoveredHourIdx: -1

  // Animated Sun Arc reveal progress (0 -> actualSunProgress when Detaylar tab opens)
  property real sunAnimFactor: 0.0
  // Continuous animation phase for Hero atmospheric effects
  property real fxPhase: 0.0

  readonly property bool gameModeActive: !!(ipc && ipc.hyprState && ipc.hyprState.config && ipc.hyprState.config.game_mode)
  readonly property var weather: (ipc && ipc.weatherState) ? ipc.weatherState : null
  readonly property bool hasData: !!(weather && weather.has_data)
  readonly property bool isSyncing: !!(weather && weather.syncing)
  readonly property var activeCity: (weather && weather.active_city) ? weather.active_city : null
  readonly property var savedCities: (weather && weather.saved_cities) ? weather.saved_cities : []
  readonly property var current: (weather && weather.current) ? weather.current : null
  readonly property var airQuality: (weather && weather.air_quality) ? weather.air_quality : null
  readonly property bool hasAirQuality: !!(airQuality && airQuality.available)
  readonly property var hourlyList: (weather && weather.hourly) ? weather.hourly : []
  readonly property var dailyList: (weather && weather.daily) ? weather.daily : []
  readonly property var searchResults: (ipc && ipc.weatherCitySearchResults) ? ipc.weatherCitySearchResults : []

  readonly property string windUnitLabel: (weather && weather.wind_unit === "ms") ? "m/s" : "km/s"
  readonly property string cityName: (activeCity && activeCity.name) ? activeCity.name : "İzmir"
  readonly property string cityCountry: (activeCity && activeCity.country) ? activeCity.country : ""
  readonly property string lastUpdated: (weather && weather.last_updated) ? weather.last_updated : ""
  readonly property string conditionText: (current && current.condition) ? current.condition : "Yükleniyor..."
  readonly property string iconGlyph: (current && current.icon) ? current.icon : "󰖕"
  readonly property string weatherCategory: (current && current.category) ? current.category : "partly_cloudy"

  function fmtTemp(val) {
    if (val === undefined || val === null || isNaN(Number(val))) return "--°"
    return Math.round(Number(val)) + "°"
  }

  function iconTintColor(category) {
    if (category === "clear_day") return Style.accentYellow
    if (category === "clear_night") return Style.accent
    if (category === "partly_cloudy") return Style.accentYellow
    if (category === "rain" || category === "snow") return Style.accentCyan
    if (category === "storm") return Style.accentOrange
    return Style.textSecondary
  }

  function heroPrimaryTint(category) {
    if (category === "clear_day") return Style.accentYellow
    if (category === "clear_night") return Style.accent
    if (category === "partly_cloudy") return Style.accentCyan
    if (category === "rain") return Style.accent
    if (category === "snow") return Style.accentCyan
    if (category === "storm") return Style.accentOrange
    return Style.textMuted
  }

  function aqiColor(category) {
    if (category === "good") return Style.accentGreen
    if (category === "fair") return Style.accentCyan
    if (category === "moderate") return Style.accentYellow
    if (category === "poor") return Style.accentOrange
    return Style.accentRed
  }

  function uvLevelText(uv) {
    let v = Number(uv || 0)
    if (v < 3) return "Düşük"
    if (v < 6) return "Orta"
    if (v < 8) return "Yüksek"
    if (v < 11) return "Çok Yüksek"
    return "Aşırı"
  }

  function humidityLevelText(h) {
    let v = Number(h || 0)
    if (v < 35) return "Kuru"
    if (v <= 65) return "İdeal"
    return "Nemli"
  }

  function pressureLevelText(p) {
    let v = Number(p || 0)
    if (v <= 0) return "—"
    if (v < 1005) return "Düşük"
    if (v <= 1022) return "Normal"
    return "Yüksek"
  }

  function parseHHMMToMin(str) {
    if (!str || str.indexOf(":") === -1) return -1
    let parts = str.split(":")
    let h = parseInt(parts[0], 10)
    let m = parseInt(parts[1], 10)
    if (isNaN(h) || isNaN(m)) return -1
    return h * 60 + m
  }

  readonly property real sunDayProgress: {
    if (!hasData || !current) return 0.5
    let sr = parseHHMMToMin(current.sunrise)
    let ss = parseHHMMToMin(current.sunset)
    if (sr < 0 || ss <= sr) return current.is_day ? 0.5 : 0.0
    let now = new Date()
    let nowMin = now.getHours() * 60 + now.getMinutes()
    if (nowMin <= sr) return 0.0
    if (nowMin >= ss) return 1.0
    return (nowMin - sr) / (ss - sr)
  }

  readonly property bool isSunAboveHorizon: {
    if (!hasData || !current) return true
    let sr = parseHHMMToMin(current.sunrise)
    let ss = parseHHMMToMin(current.sunset)
    if (sr < 0 || ss <= sr) return !!current.is_day
    let now = new Date()
    let nowMin = now.getHours() * 60 + now.getMinutes()
    return nowMin >= sr && nowMin <= ss
  }

  readonly property string daylightDurationText: {
    if (!hasData || !current) return "--"
    let sr = parseHHMMToMin(current.sunrise)
    let ss = parseHHMMToMin(current.sunset)
    if (sr < 0 || ss <= sr) return "--"
    let diff = ss - sr
    let hrs = Math.floor(diff / 60)
    let mins = diff % 60
    return hrs + "s " + mins + "dk"
  }

  // Global 7-day min/max bounds for proportional temperature bars
  readonly property real weekMinTemp: {
    if (!dailyList || dailyList.length === 0) return 0
    let m = 999
    for (let i = 0; i < dailyList.length; i++) {
      let v = Number(dailyList[i].temp_min)
      if (!isNaN(v) && v < m) m = v
    }
    return m === 999 ? 0 : m
  }
  readonly property real weekMaxTemp: {
    if (!dailyList || dailyList.length === 0) return 30
    let m = -999
    for (let i = 0; i < dailyList.length; i++) {
      let v = Number(dailyList[i].temp_max)
      if (!isNaN(v) && v > m) m = v
    }
    return m === -999 ? 30 : m
  }

  // Precomputed deterministic particles for Hero atmospheric effects
  property var fxParticles: []

  Component.onCompleted: {
    let arr = []
    for (let i = 0; i < 28; i++) {
      let seed = (i * 137.508) % 100
      arr.push({
        rx: (seed / 100.0),
        ry: ((i * 53.1) % 100) / 100.0,
        speed: 0.35 + ((i * 29) % 10) * 0.08,
        size: 1.0 + ((i * 17) % 4) * 0.55,
        phase: (i * 1.17) % (Math.PI * 2)
      })
    }
    fxParticles = arr
    if (ipc) ipc.requestWeather()
  }

  // Lightweight 30fps driver for Hero atmospheric effects (auto-pauses in Game Mode or when hidden)
  Timer {
    id: fxTimer
    interval: 33
    repeat: true
    running: root.visible && !root.showCityManager && !root.gameModeActive
    onTriggered: {
      root.fxPhase += 0.033
      if (heroFxCanvas && heroFxCanvas.visible) {
        heroFxCanvas.requestPaint()
      }
    }
  }

  // Smooth Sun Arc entrance animation when Detaylar tab opens
  NumberAnimation {
    id: sunRevealAnim
    target: root
    property: "sunAnimFactor"
    from: 0.0
    to: 1.0
    duration: 780
    easing.type: Easing.OutCubic
  }

  onSunAnimFactorChanged: {
    if (sunArcCanvas && sunArcCanvas.visible) sunArcCanvas.requestPaint()
  }

  onCurrentTabChanged: {
    if (currentTab === 0 && sparkCanvas) {
      sparkCanvas.requestPaint()
    } else if (currentTab === 2) {
      if (root.gameModeActive) {
        root.sunAnimFactor = 1.0
        if (sunArcCanvas) sunArcCanvas.requestPaint()
      } else {
        sunRevealAnim.restart()
      }
    }
  }

  Connections {
    target: root.ipc
    function onWeatherCitySearchUpdated(payload) {
      root.isSearchingCities = false
    }
    function onWeatherUpdated(payload) {
      if (sparkCanvas) sparkCanvas.requestPaint()
      if (sunArcCanvas && root.currentTab === 2) sunArcCanvas.requestPaint()
    }
  }

  Timer {
    id: searchDebounce
    interval: 340
    repeat: false
    onTriggered: {
      let q = citySearchInput.text.trim()
      if (q.length >= 2 && root.ipc) {
        root.isSearchingCities = true
        root.ipc.searchWeatherCities(q)
      } else {
        root.isSearchingCities = false
      }
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: 10

    // =========================================================================
    // 1. HEADER
    // =========================================================================
    CCViewHeader {
      title: root.showCityManager ? "Şehirler" : root.cityName
      subtitle: {
        if (root.showCityManager) return "Şehir ara, ekle veya aktif konumu değiştir"
        let parts = []
        if (root.cityCountry.length > 0) parts.push(root.cityCountry)
        if (root.lastUpdated.length > 0) parts.push("Güncellendi " + root.lastUpdated)
        else if (root.isSyncing) parts.push("Güncelleniyor...")
        return parts.join(" · ")
      }
      onBackRequested: {
        if (root.showCityManager) {
          root.showCityManager = false
          citySearchInput.text = ""
        } else {
          root.backRequested()
        }
      }

      // City Manager Toggle Pill
      Rectangle {
        Layout.preferredHeight: 26
        Layout.preferredWidth: cityBtnRow.implicitWidth + 16
        radius: 13
        color: root.showCityManager
          ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22)
          : (cityBtnMouse.containsMouse ? Style.surfaceHover : Style.surface)
        border.color: root.showCityManager ? Style.accent : Style.borderSubtle
        border.width: 1

        Behavior on color { ColorAnimation { duration: 140 } }

        Row {
          id: cityBtnRow
          anchors.centerIn: parent
          spacing: 5

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.showCityManager ? "󰖕" : "󰍉"
            font.pixelSize: 12
            color: root.showCityManager ? Style.accent : Style.textPrimary
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.showCityManager ? "Tahmin" : "Şehirler"
            font.family: Style.fontDisplay
            font.pixelSize: 11
            font.weight: Font.Medium
            color: root.showCityManager ? Style.accent : Style.textPrimary
          }
        }

        MouseArea {
          id: cityBtnMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.showCityManager = !root.showCityManager
            if (root.showCityManager) {
              citySearchInput.forceActiveFocus()
            } else {
              citySearchInput.text = ""
            }
          }
        }
      }

      // Manual Refresh Circular Button
      Rectangle {
        Layout.preferredWidth: 26
        Layout.preferredHeight: 26
        radius: 13
        color: refreshMouse.containsMouse ? Style.surfaceHover : Style.surface
        border.color: root.isSyncing ? Style.accent : Style.borderSubtle
        border.width: 1

        Behavior on color { ColorAnimation { duration: 140 } }

        Text {
          id: refreshGlyph
          anchors.centerIn: parent
          text: "󰑐"
          font.pixelSize: 14
          color: root.isSyncing ? Style.accent : Style.textPrimary

          RotationAnimation on rotation {
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
            running: root.isSyncing && !root.gameModeActive
            onStopped: refreshGlyph.rotation = 0
          }
        }

        MouseArea {
          id: refreshMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (root.ipc && !root.isSyncing) {
              root.ipc.refreshWeather()
            }
          }
        }
      }
    }

    // =========================================================================
    // 2. MAIN FORECAST VIEW (!showCityManager)
    // =========================================================================
    ColumnLayout {
      visible: !root.showCityManager
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: 10

      // Atmospheric Hero Card with Animated Weather Effects
      Rectangle {
        id: heroCard
        Layout.fillWidth: true
        Layout.preferredHeight: 88
        radius: 16
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        clip: true

        // Weather-category atmospheric gradient backdrop
        Rectangle {
          id: heroBgTint
          anchors.fill: parent
          radius: parent.radius
          readonly property color tint: root.heroPrimaryTint(root.weatherCategory)
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(heroBgTint.tint.r, heroBgTint.tint.g, heroBgTint.tint.b, 0.24) }
            GradientStop { position: 0.55; color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.08) }
            GradientStop { position: 1.0; color: "transparent" }
          }
        }

        // Animated Weather Atmosphere Canvas (Rain, Snow, Sun Corona, Stars, Mist, Storm)
        Canvas {
          id: heroFxCanvas
          anchors.fill: parent
          visible: !root.gameModeActive
          opacity: 0.85

          onPaint: {
            let ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0) return

            let cat = root.weatherCategory
            let t = root.fxPhase
            let pts = root.fxParticles || []

            if (cat === "clear_day") {
              // Soft breathing golden sun glow in top-right + drifting warm motes
              let pulse = 0.88 + 0.12 * Math.sin(t * 1.4)
              let cx = width * 0.86
              let cy = height * 0.18
              let r = height * 0.95 * pulse
              let grad = ctx.createRadialGradient(cx, cy, 4, cx, cy, r)
              grad.addColorStop(0, Qt.rgba(Style.accentYellow.r, Style.accentYellow.g, Style.accentYellow.b, 0.26))
              grad.addColorStop(0.5, Qt.rgba(Style.accentYellow.r, Style.accentYellow.g, Style.accentYellow.b, 0.07))
              grad.addColorStop(1, "rgba(0,0,0,0)")
              ctx.fillStyle = grad
              ctx.fillRect(0, 0, width, height)

              for (let i = 0; i < Math.min(12, pts.length); i++) {
                let p = pts[i]
                let x = ((p.rx * width + Math.sin(t * 0.5 + p.phase) * 18) + width) % width
                let y = ((p.ry * height - t * p.speed * 5) % height + height) % height
                let a = 0.10 + 0.14 * (0.5 + 0.5 * Math.sin(t * 1.8 + p.phase))
                ctx.beginPath()
                ctx.arc(x, y, p.size * 0.9, 0, Math.PI * 2)
                ctx.fillStyle = Qt.rgba(Style.accentYellow.r, Style.accentYellow.g, Style.accentYellow.b, a)
                ctx.fill()
              }
            } else if (cat === "clear_night") {
              // Twinkling stars + subtle cool lunar glow
              let grad = ctx.createRadialGradient(width * 0.85, height * 0.2, 2, width * 0.85, height * 0.2, height * 0.85)
              grad.addColorStop(0, Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.22))
              grad.addColorStop(1, "rgba(0,0,0,0)")
              ctx.fillStyle = grad
              ctx.fillRect(0, 0, width, height)

              for (let i = 0; i < Math.min(20, pts.length); i++) {
                let p = pts[i]
                let tw = 0.15 + 0.45 * (0.5 + 0.5 * Math.sin(t * (1.2 + p.speed) + p.phase))
                ctx.beginPath()
                ctx.arc(p.rx * width, p.ry * height * 0.85, p.size * 0.65, 0, Math.PI * 2)
                ctx.fillStyle = Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, tw)
                ctx.fill()
              }
            } else if (cat === "rain" || cat === "storm") {
              // Subtle ambient lightning flash for storms
              if (cat === "storm") {
                let cycle = t % 5.2
                let flash = 0.0
                if (cycle > 4.65 && cycle < 4.78) flash = 0.20
                else if (cycle > 4.84 && cycle < 4.94) flash = 0.12
                if (flash > 0) {
                  ctx.fillStyle = Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, flash)
                  ctx.fillRect(0, 0, width, height)
                }
              }

              // Slanted falling rain streaks
              ctx.lineCap = "round"
              for (let i = 0; i < pts.length; i++) {
                let p = pts[i]
                let fall = (p.ry * height + t * p.speed * 135) % (height + 24) - 12
                let x = ((p.rx * width - t * p.speed * 26) % width + width) % width
                let len = 8 + p.size * 3.5
                ctx.beginPath()
                ctx.moveTo(x, fall)
                ctx.lineTo(x - 3.2, fall + len)
                ctx.strokeStyle = Qt.rgba(Style.accentCyan.r, Style.accentCyan.g, Style.accentCyan.b, 0.16 + p.size * 0.07)
                ctx.lineWidth = 1.0 + p.size * 0.2
                ctx.stroke()
              }
            } else if (cat === "snow") {
              // Gently swaying falling snowflakes
              for (let i = 0; i < pts.length; i++) {
                let p = pts[i]
                let y = (p.ry * height + t * p.speed * 28) % (height + 10) - 5
                let x = ((p.rx * width + Math.sin(t * 1.3 + p.phase) * 14) % width + width) % width
                ctx.beginPath()
                ctx.arc(x, y, 0.9 + p.size * 0.65, 0, Math.PI * 2)
                ctx.fillStyle = Qt.rgba(1, 1, 1, 0.24 + p.size * 0.08)
                ctx.fill()
              }
            } else {
              // Partly cloudy / Cloudy / Fog: smooth drifting translucent cloud wisps
              for (let i = 0; i < 4; i++) {
                let speed = 10 + i * 4
                let w = 130 + i * 35
                let h = 34 + i * 8
                let x = ((i * 140 + t * speed) % (width + w)) - w * 0.5
                let y = 14 + i * 18
                let grad = ctx.createRadialGradient(x, y, 4, x, y, w * 0.55)
                grad.addColorStop(0, Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.09))
                grad.addColorStop(1, "rgba(0,0,0,0)")
                ctx.fillStyle = grad
                ctx.fillRect(x - w, y - h, w * 2, h * 2)
              }
            }
          }
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 16
          anchors.rightMargin: 16
          spacing: 14

          // Hero Weather Icon
          Text {
            text: root.iconGlyph
            font.pixelSize: 42
            color: root.iconTintColor(root.weatherCategory)
            Layout.alignment: Qt.AlignVCenter
          }

          // Temperature + Condition
          RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
              text: root.hasData ? root.fmtTemp(root.current.temperature) : "--°"
              font.family: Style.fontDisplay
              font.pixelSize: 38
              font.weight: Font.Bold
              color: Style.textPrimary
              Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: 2

              Text {
                text: root.conditionText
                font.family: Style.fontDisplay
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Style.textPrimary
                elide: Text.ElideRight
                Layout.fillWidth: true
              }

              Text {
                text: root.hasData
                  ? ("Hissedilen " + root.fmtTemp(root.current.apparent_temperature))
                  : (root.weather && root.weather.error ? root.weather.error : "Veri alınıyor...")
                font.family: Style.fontText
                font.pixelSize: 11
                color: Style.textSecondary
                elide: Text.ElideRight
                Layout.fillWidth: true
              }
            }
          }

          // Right Summary Column (High/Low + AQI + Humidity/Wind)
          ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 5

            Row {
              Layout.alignment: Qt.AlignRight
              spacing: 5

              // AQI Micro Badge
              Rectangle {
                visible: root.hasAirQuality
                height: 22
                implicitWidth: heroAqiRow.implicitWidth + 12
                radius: 11
                readonly property color col: root.aqiColor(root.airQuality ? root.airQuality.category : "good")
                color: Qt.rgba(col.r, col.g, col.b, 0.16)
                border.color: Qt.rgba(col.r, col.g, col.b, 0.42)
                border.width: 1

                Row {
                  id: heroAqiRow
                  anchors.centerIn: parent
                  spacing: 4
                  Rectangle {
                    width: 5; height: 5; radius: 2.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: parent.parent.col
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "AQI " + (root.airQuality ? root.airQuality.european_aqi : "--")
                    font.family: Style.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    color: parent.parent.col
                  }
                }
              }

              // High/Low Pill
              Rectangle {
                height: 22
                implicitWidth: hiLoTxt.implicitWidth + 14
                radius: 11
                color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.07)
                border.color: Style.borderSubtle
                border.width: 1

                Text {
                  id: hiLoTxt
                  anchors.centerIn: parent
                  text: root.hasData
                    ? ("Y:" + root.fmtTemp(root.current.temp_max) + "  D:" + root.fmtTemp(root.current.temp_min))
                    : "Y:--°  D:--°"
                  font.family: Style.fontDisplay
                  font.pixelSize: 11
                  font.weight: Font.DemiBold
                  color: Style.textPrimary
                }
              }
            }

            Row {
              Layout.alignment: Qt.AlignRight
              spacing: 8

              Text {
                text: "󰖎 " + (root.hasData ? ("%" + root.current.humidity) : "--")
                font.family: Style.fontText
                font.pixelSize: 10
                color: Style.textMuted
              }

              Text {
                text: "󰖝 " + (root.hasData ? (Math.round(root.current.wind_speed) + " " + root.windUnitLabel) : "--")
                font.family: Style.fontText
                font.pixelSize: 10
                color: Style.textMuted
              }
            }
          }
        }
      }

      // Segmented Tab Control
      CCSegmentedControl {
        currentIndex: root.currentTab
        items: [
          { "label": "Saatlik", "icon": "󰥔" },
          { "label": "7 Günlük", "icon": "󰃭" },
          { "label": "Detaylar", "icon": "󰋼" }
        ]
        onSelected: idx => {
          root.currentTab = idx
        }
      }

      // Tab Content Area
      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // ---------------------------------------------------------------------
        // TAB 0: HOURLY FORECAST (24h Strip + Interactive Temperature Curve)
        // ---------------------------------------------------------------------
        ColumnLayout {
          visible: root.currentTab === 0
          anchors.fill: parent
          spacing: 8

          // Horizontal Scrollable Hourly Cards
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 112

            Flickable {
              id: hourlyFlick
              anchors.fill: parent
              contentWidth: hourlyRow.implicitWidth
              contentHeight: height
              flickableDirection: Flickable.HorizontalFlick
              boundsBehavior: Flickable.StopAtBounds
              clip: true

              Row {
                id: hourlyRow
                height: parent.height
                spacing: 7

                Repeater {
                  model: root.hourlyList

                  delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isNow: index === 0
                    readonly property bool isHighlighted: index === root.hoveredHourIdx

                    width: 60
                    height: hourlyFlick.height
                    radius: 13
                    color: (isNow || isHighlighted)
                      ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, isHighlighted ? 0.24 : 0.15)
                      : Style.surface
                    border.color: (isNow || isHighlighted)
                      ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, isHighlighted ? 0.65 : 0.42)
                      : Style.borderSubtle
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 120 } }

                    ColumnLayout {
                      anchors.fill: parent
                      anchors.topMargin: 8
                      anchors.bottomMargin: 8
                      spacing: 3

                      Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: isNow ? "Şimdi" : (modelData.time || "")
                        font.family: Style.fontDisplay
                        font.pixelSize: 10
                        font.weight: (isNow || isHighlighted) ? Font.DemiBold : Font.Medium
                        color: (isNow || isHighlighted) ? Style.accent : Style.textSecondary
                      }

                      Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.icon || "󰖕"
                        font.pixelSize: 21
                        color: {
                          if (modelData.precip_prob >= 40) return Style.accentCyan
                          return modelData.is_day ? Style.accentYellow : Style.accent
                        }
                      }

                      Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.fmtTemp(modelData.temperature)
                        font.family: Style.fontDisplay
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: Style.textPrimary
                      }

                      Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: (modelData.precip_prob > 0) ? ("󰖎 " + modelData.precip_prob + "%") : " "
                        font.family: Style.fontText
                        font.pixelSize: 9
                        color: Style.accentCyan
                      }
                    }

                    MouseArea {
                      anchors.fill: parent
                      hoverEnabled: true
                      onEntered: {
                        root.hoveredHourIdx = index
                        sparkCanvas.requestPaint()
                      }
                      onExited: {
                        if (root.hoveredHourIdx === index) {
                          root.hoveredHourIdx = -1
                          sparkCanvas.requestPaint()
                        }
                      }
                    }
                  }
                }
              }
            }

            // Mouse wheel vertical -> horizontal smooth scroll
            WheelHandler {
              acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
              onWheel: event => {
                let delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                let maxX = Math.max(0, hourlyFlick.contentWidth - hourlyFlick.width)
                hourlyFlick.contentX = Math.max(0, Math.min(maxX, hourlyFlick.contentX - delta * 0.65))
              }
            }
          }

          // Interactive 24-Hour Temperature Trend Sparkline Card
          Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 13
            color: Style.surface
            border.color: root.hoveredHourIdx >= 0 ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35) : Style.borderSubtle
            border.width: 1
            clip: true

            Behavior on border.color { ColorAnimation { duration: 140 } }

            RowLayout {
              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.topMargin: 7
              anchors.leftMargin: 12
              anchors.rightMargin: 12

              Text {
                text: "24 Saatlik Sıcaklık Eğrisi"
                font.family: Style.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Medium
                color: Style.textMuted
                Layout.fillWidth: true
              }

              Text {
                text: {
                  if (!root.hourlyList || root.hourlyList.length === 0) return ""
                  if (root.hoveredHourIdx >= 0 && root.hoveredHourIdx < root.hourlyList.length) {
                    let h = root.hourlyList[root.hoveredHourIdx]
                    let tLbl = root.hoveredHourIdx === 0 ? "Şimdi" : (h.time || "")
                    let pStr = (h.precip_prob > 0) ? (" · 󰖎 %" + h.precip_prob) : ""
                    return tLbl + " · " + (h.icon || "") + " " + root.fmtTemp(h.temperature) + pStr
                  }
                  let mn = 999, mx = -999
                  for (let i = 0; i < root.hourlyList.length; i++) {
                    let t = Number(root.hourlyList[i].temperature)
                    if (t < mn) mn = t
                    if (t > mx) mx = t
                  }
                  return "En Düşük " + Math.round(mn) + "° · En Yüksek " + Math.round(mx) + "°"
                }
                font.family: Style.fontDisplay
                font.pixelSize: 10
                font.weight: root.hoveredHourIdx >= 0 ? Font.DemiBold : Font.Normal
                color: root.hoveredHourIdx >= 0 ? Style.accent : Style.textSecondary
              }
            }

            Item {
              id: sparkContainer
              anchors.fill: parent
              anchors.topMargin: 24
              anchors.bottomMargin: 8
              anchors.leftMargin: 12
              anchors.rightMargin: 12

              Canvas {
                id: sparkCanvas
                anchors.fill: parent

                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()

                onPaint: {
                  let ctx = getContext("2d")
                  ctx.clearRect(0, 0, width, height)
                  let pts = root.hourlyList
                  if (!pts || pts.length < 2 || width <= 10 || height <= 10) return

                  let minT = 999, maxT = -999
                  for (let i = 0; i < pts.length; i++) {
                    let v = Number(pts[i].temperature)
                    if (v < minT) minT = v
                    if (v > maxT) maxT = v
                  }
                  let span = Math.max(2.0, maxT - minT)
                  let padY = 8
                  let usableH = Math.max(4, height - padY * 2)
                  let stepX = width / (pts.length - 1)

                  let coords = []
                  for (let i = 0; i < pts.length; i++) {
                    let x = i * stepX
                    let norm = (Number(pts[i].temperature) - minT) / span
                    let y = padY + (1.0 - norm) * usableH
                    coords.push({ x: x, y: y })
                  }

                  // Soft gradient area fill
                  let grad = ctx.createLinearGradient(0, 0, 0, height)
                  grad.addColorStop(0, Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.28))
                  grad.addColorStop(1, Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.01))

                  ctx.beginPath()
                  ctx.moveTo(coords[0].x, height)
                  ctx.lineTo(coords[0].x, coords[0].y)
                  for (let i = 0; i < coords.length - 1; i++) {
                    let xc = (coords[i].x + coords[i + 1].x) / 2
                    let yc = (coords[i].y + coords[i + 1].y) / 2
                    ctx.quadraticCurveTo(coords[i].x, coords[i].y, xc, yc)
                  }
                  ctx.lineTo(coords[coords.length - 1].x, coords[coords.length - 1].y)
                  ctx.lineTo(coords[coords.length - 1].x, height)
                  ctx.closePath()
                  ctx.fillStyle = grad
                  ctx.fill()

                  // Smooth curve stroke
                  ctx.beginPath()
                  ctx.moveTo(coords[0].x, coords[0].y)
                  for (let i = 0; i < coords.length - 1; i++) {
                    let xc = (coords[i].x + coords[i + 1].x) / 2
                    let yc = (coords[i].y + coords[i + 1].y) / 2
                    ctx.quadraticCurveTo(coords[i].x, coords[i].y, xc, yc)
                  }
                  ctx.lineTo(coords[coords.length - 1].x, coords[coords.length - 1].y)
                  ctx.strokeStyle = Style.accent
                  ctx.lineWidth = 2.0
                  ctx.stroke()

                  // Active / Hovered Crosshair & Glow Marker
                  let focusIdx = (root.hoveredHourIdx >= 0 && root.hoveredHourIdx < coords.length) ? root.hoveredHourIdx : 0
                  let fc = coords[focusIdx]

                  if (root.hoveredHourIdx >= 0) {
                    ctx.beginPath()
                    ctx.moveTo(fc.x, 0)
                    ctx.lineTo(fc.x, height)
                    ctx.strokeStyle = Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.45)
                    ctx.lineWidth = 1.0
                    ctx.stroke()

                    // Outer glow ring
                    ctx.beginPath()
                    ctx.arc(fc.x, fc.y, 6.5, 0, Math.PI * 2)
                    ctx.fillStyle = Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.30)
                    ctx.fill()
                  }

                  // Core point dot
                  ctx.beginPath()
                  ctx.arc(focusIdx === 0 ? fc.x + 2 : fc.x, fc.y, root.hoveredHourIdx >= 0 ? 3.6 : 3.0, 0, Math.PI * 2)
                  ctx.fillStyle = Style.textPrimary
                  ctx.fill()
                }
              }

              // Floating Interactive Tooltip Capsule
              Rectangle {
                id: sparkTooltip
                visible: root.hoveredHourIdx >= 0 && root.hourlyList && root.hoveredHourIdx < root.hourlyList.length
                readonly property var item: (visible ? root.hourlyList[root.hoveredHourIdx] : null)
                readonly property real rawX: {
                  if (!root.hourlyList || root.hourlyList.length < 2) return 0
                  return (root.hoveredHourIdx / (root.hourlyList.length - 1)) * sparkContainer.width
                }
                x: Math.max(2, Math.min(sparkContainer.width - width - 2, rawX - width / 2))
                y: 0
                height: 22
                width: ttRow.implicitWidth + 14
                radius: 11
                color: Qt.rgba(0, 0, 0, 0.76)
                border.color: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.50)
                border.width: 1
                z: 10

                Behavior on x {
                  enabled: !root.gameModeActive
                  NumberAnimation { duration: 75; easing.type: Easing.OutCubic }
                }

                Row {
                  id: ttRow
                  anchors.centerIn: parent
                  spacing: 5

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: sparkTooltip.item ? (root.hoveredHourIdx === 0 ? "Şimdi" : sparkTooltip.item.time) : ""
                    font.family: Style.fontDisplay
                    font.pixelSize: 9
                    font.weight: Font.Medium
                    color: Style.textSecondary
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: sparkTooltip.item ? (sparkTooltip.item.icon || "") : ""
                    font.pixelSize: 11
                    color: Style.accentYellow
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: sparkTooltip.item ? root.fmtTemp(sparkTooltip.item.temperature) : ""
                    font.family: Style.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: Style.textPrimary
                  }
                  Text {
                    visible: !!(sparkTooltip.item && sparkTooltip.item.precip_prob > 0)
                    anchors.verticalCenter: parent.verticalCenter
                    text: sparkTooltip.item ? ("󰖎 " + sparkTooltip.item.precip_prob + "%") : ""
                    font.family: Style.fontText
                    font.pixelSize: 9
                    color: Style.accentCyan
                  }
                }
              }

              // Interactive Hover Scrubbing Area
              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                onPositionChanged: mouse => {
                  let pts = root.hourlyList
                  if (!pts || pts.length < 2 || width <= 0) return
                  let idx = Math.round((mouse.x / width) * (pts.length - 1))
                  idx = Math.max(0, Math.min(pts.length - 1, idx))
                  if (root.hoveredHourIdx !== idx) {
                    root.hoveredHourIdx = idx
                    sparkCanvas.requestPaint()
                  }
                }
                onExited: {
                  root.hoveredHourIdx = -1
                  sparkCanvas.requestPaint()
                }
              }
            }
          }
        }

        // ---------------------------------------------------------------------
        // TAB 1: 7-DAY FORECAST (Proportional Temperature Range Bars)
        // ---------------------------------------------------------------------
        Rectangle {
          visible: root.currentTab === 1
          anchors.fill: parent
          radius: 14
          color: Style.surface
          border.color: Style.borderSubtle
          border.width: 1
          clip: true

          ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 0

            Repeater {
              model: root.dailyList

              delegate: Item {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real span: Math.max(1.0, root.weekMaxTemp - root.weekMinTemp)
                readonly property real startRatio: Math.max(0.0, Math.min(1.0, (Number(modelData.temp_min) - root.weekMinTemp) / span))
                readonly property real endRatio: Math.max(startRatio + 0.08, Math.min(1.0, (Number(modelData.temp_max) - root.weekMinTemp) / span))

                RowLayout {
                  anchors.fill: parent
                  spacing: 10

                  Text {
                    Layout.preferredWidth: 50
                    text: modelData.day_label || ""
                    font.family: Style.fontDisplay
                    font.pixelSize: 12
                    font.weight: index === 0 ? Font.DemiBold : Font.Medium
                    color: index === 0 ? Style.textPrimary : Style.textSecondary
                  }

                  Text {
                    Layout.preferredWidth: 22
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData.icon || "󰖕"
                    font.pixelSize: 16
                    color: (modelData.precip_prob >= 40) ? Style.accentCyan : Style.accentYellow
                  }

                  Text {
                    Layout.preferredWidth: 40
                    text: (modelData.precip_prob > 0) ? ("󰖎 " + modelData.precip_prob + "%") : ""
                    font.family: Style.fontText
                    font.pixelSize: 10
                    color: Style.accentCyan
                  }

                  Text {
                    Layout.preferredWidth: 96
                    text: modelData.condition || ""
                    font.family: Style.fontText
                    font.pixelSize: 10
                    color: Style.textMuted
                    elide: Text.ElideRight
                  }

                  Text {
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: root.fmtTemp(modelData.temp_min)
                    font.family: Style.fontDisplay
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Style.textSecondary
                  }

                  Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    radius: 2.5
                    color: Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.10)

                    Rectangle {
                      x: parent.width * startRatio
                      width: Math.max(8, parent.width * (endRatio - startRatio))
                      height: parent.height
                      radius: height / 2
                      gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Style.accentCyan }
                        GradientStop { position: 0.55; color: Style.accentYellow }
                        GradientStop { position: 1.0; color: Style.accentOrange }
                      }
                    }
                  }

                  Text {
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: root.fmtTemp(modelData.temp_max)
                    font.family: Style.fontDisplay
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Style.textPrimary
                  }
                }

                Rectangle {
                  visible: index < root.dailyList.length - 1
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  height: 1
                  color: Style.borderSubtle
                  opacity: 0.55
                }
              }
            }
          }
        }

        // ---------------------------------------------------------------------
        // TAB 2: DETAILS (Animated Sun Arc + Air Quality + 5 Telemetry Tiles)
        // ---------------------------------------------------------------------
        Item {
          id: detailsTab
          visible: root.currentTab === 2
          anchors.fill: parent

          // Top Row: Sun Arc Card (50%) + Air Quality Card (50%)
          RowLayout {
            id: detailsTopRow
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.min(124, Math.max(100, Math.floor((parent.height - 8) * 0.55)))
            spacing: 8

            // 1. Animated Sun Arc Card
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                RowLayout {
                  Layout.fillWidth: true
                  spacing: 5
                  Text { text: "󰖜"; font.pixelSize: 13; color: Style.accentOrange }
                  Text {
                    text: "Güneş Yayı"
                    font.family: Style.fontDisplay
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: Style.textMuted
                    Layout.fillWidth: true
                  }
                  Text {
                    text: root.daylightDurationText
                    font.family: Style.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Style.textSecondary
                  }
                }

                // Animated Sun Trajectory Canvas
                Canvas {
                  id: sunArcCanvas
                  Layout.fillWidth: true
                  Layout.fillHeight: true

                  onWidthChanged: requestPaint()
                  onHeightChanged: requestPaint()
                  onVisibleChanged: if (visible) requestPaint()

                  onPaint: {
                    let ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    if (width < 20 || height < 16) return

                    let padX = 14
                    let horizonY = height - 8
                    let arcW = width - padX * 2
                    let peakH = Math.max(12, horizonY - 9)
                    let targetP = root.sunDayProgress * root.sunAnimFactor

                    // Horizon baseline
                    ctx.beginPath()
                    ctx.moveTo(padX - 6, horizonY)
                    ctx.lineTo(width - padX + 6, horizonY)
                    ctx.strokeStyle = Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.14)
                    ctx.lineWidth = 1.0
                    ctx.stroke()

                    // Full daylight track arc (sine arch)
                    ctx.beginPath()
                    let steps = 48
                    for (let i = 0; i <= steps; i++) {
                      let u = i / steps
                      let x = padX + u * arcW
                      let y = horizonY - Math.sin(u * Math.PI) * peakH
                      if (i === 0) ctx.moveTo(x, y)
                      else ctx.lineTo(x, y)
                    }
                    ctx.strokeStyle = Qt.rgba(Style.textPrimary.r, Style.textPrimary.g, Style.textPrimary.b, 0.14)
                    ctx.lineWidth = 2.0
                    ctx.stroke()

                    // Traversed golden sunlight arc + warm ambient fill
                    if (targetP > 0.005) {
                      let progSteps = Math.max(2, Math.round(steps * targetP))

                      // Fill under elapsed arc
                      let fillGrad = ctx.createLinearGradient(0, horizonY - peakH, 0, horizonY)
                      fillGrad.addColorStop(0, Qt.rgba(Style.accentYellow.r, Style.accentYellow.g, Style.accentYellow.b, 0.24))
                      fillGrad.addColorStop(1, Qt.rgba(Style.accentOrange.r, Style.accentOrange.g, Style.accentOrange.b, 0.02))
                      ctx.beginPath()
                      ctx.moveTo(padX, horizonY)
                      for (let i = 0; i <= progSteps; i++) {
                        let u = (i / progSteps) * targetP
                        let x = padX + u * arcW
                        let y = horizonY - Math.sin(u * Math.PI) * peakH
                        ctx.lineTo(x, y)
                      }
                      ctx.lineTo(padX + targetP * arcW, horizonY)
                      ctx.closePath()
                      ctx.fillStyle = fillGrad
                      ctx.fill()

                      // Golden stroke
                      let strokeGrad = ctx.createLinearGradient(padX, 0, padX + arcW, 0)
                      strokeGrad.addColorStop(0, Style.accentOrange)
                      strokeGrad.addColorStop(0.5, Style.accentYellow)
                      strokeGrad.addColorStop(1, Style.accentOrange)
                      ctx.beginPath()
                      for (let i = 0; i <= progSteps; i++) {
                        let u = (i / progSteps) * targetP
                        let x = padX + u * arcW
                        let y = horizonY - Math.sin(u * Math.PI) * peakH
                        if (i === 0) ctx.moveTo(x, y)
                        else ctx.lineTo(x, y)
                      }
                      ctx.strokeStyle = strokeGrad
                      ctx.lineWidth = 2.4
                      ctx.stroke()
                    }

                    // Sun Orb Marker
                    let sunX = padX + targetP * arcW
                    let sunY = horizonY - Math.sin(targetP * Math.PI) * peakH
                    let orbColor = root.isSunAboveHorizon ? Style.accentYellow : Style.accent

                    // Soft outer glow
                    ctx.beginPath()
                    ctx.arc(sunX, sunY, 8.5, 0, Math.PI * 2)
                    ctx.fillStyle = Qt.rgba(orbColor.r, orbColor.g, orbColor.b, 0.26)
                    ctx.fill()

                    // Mid halo
                    ctx.beginPath()
                    ctx.arc(sunX, sunY, 5.2, 0, Math.PI * 2)
                    ctx.fillStyle = Qt.rgba(orbColor.r, orbColor.g, orbColor.b, 0.55)
                    ctx.fill()

                    // Crisp sun core
                    ctx.beginPath()
                    ctx.arc(sunX, sunY, 3.0, 0, Math.PI * 2)
                    ctx.fillStyle = "#ffffff"
                    ctx.fill()
                  }
                }

                // Sunrise & Sunset footer
                RowLayout {
                  Layout.fillWidth: true
                  Text {
                    text: "󰖜 " + ((root.hasData && root.current.sunrise) ? root.current.sunrise : "--:--")
                    font.family: Style.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Style.textPrimary
                  }
                  Item { Layout.fillWidth: true }
                  Text {
                    text: "󰖛 " + ((root.hasData && root.current.sunset) ? root.current.sunset : "--:--")
                    font.family: Style.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Style.textSecondary
                  }
                }
              }
            }

            // 2. Air Quality (European AQI + PM2.5 / PM10 / O3)
            Rectangle {
              id: aqiCard
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              readonly property color levelCol: root.aqiColor(root.hasAirQuality ? root.airQuality.category : "good")
              readonly property real aqiRatio: root.hasAirQuality ? Math.max(0.02, Math.min(0.98, Number(root.airQuality.european_aqi) / 100.0)) : 0.1

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 5

                RowLayout {
                  Layout.fillWidth: true
                  spacing: 5
                  Text { text: "󰌪"; font.pixelSize: 13; color: aqiCard.levelCol }
                  Text {
                    text: "Hava Kalitesi"
                    font.family: Style.fontDisplay
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: Style.textMuted
                    Layout.fillWidth: true
                  }
                  Rectangle {
                    visible: root.hasAirQuality
                    height: 17
                    implicitWidth: aqiLblTxt.implicitWidth + 10
                    radius: 8.5
                    color: Qt.rgba(aqiCard.levelCol.r, aqiCard.levelCol.g, aqiCard.levelCol.b, 0.18)
                    Text {
                      id: aqiLblTxt
                      anchors.centerIn: parent
                      text: root.hasAirQuality ? root.airQuality.level : ""
                      font.family: Style.fontDisplay
                      font.pixelSize: 9
                      font.weight: Font.DemiBold
                      color: aqiCard.levelCol
                    }
                  }
                }

                RowLayout {
                  Layout.fillWidth: true
                  spacing: 6
                  Text {
                    text: root.hasAirQuality ? String(root.airQuality.european_aqi) : "--"
                    font.family: Style.fontDisplay
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    color: Style.textPrimary
                  }
                  Text {
                    text: "Avrupa AQI"
                    font.family: Style.fontText
                    font.pixelSize: 10
                    color: Style.textMuted
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 3
                  }
                }

                // Spectrum Gauge Bar with Animated Indicator Dot
                Item {
                  Layout.fillWidth: true
                  Layout.preferredHeight: 8

                  Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 5
                    radius: 2.5
                    gradient: Gradient {
                      orientation: Gradient.Horizontal
                      GradientStop { position: 0.00; color: Style.accentGreen }
                      GradientStop { position: 0.30; color: Style.accentCyan }
                      GradientStop { position: 0.55; color: Style.accentYellow }
                      GradientStop { position: 0.78; color: Style.accentOrange }
                      GradientStop { position: 1.00; color: Style.accentRed }
                    }
                  }

                  Rectangle {
                    visible: root.hasAirQuality
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, parent.width * aqiCard.aqiRatio - width / 2))
                    width: 8
                    height: 8
                    radius: 4
                    color: "#ffffff"
                    border.color: "#000000"
                    border.width: 1.2

                    Behavior on x {
                      enabled: !root.gameModeActive
                      NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
                    }
                  }
                }

                // Pollutant Readings Row
                RowLayout {
                  Layout.fillWidth: true
                  spacing: 6

                  Text {
                    text: "PM2.5 " + (root.hasAirQuality ? Number(root.airQuality.pm2_5).toFixed(1) : "--")
                    font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary
                    Layout.fillWidth: true
                  }
                  Text {
                    text: "PM10 " + (root.hasAirQuality ? Number(root.airQuality.pm10).toFixed(1) : "--")
                    font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                  }
                  Text {
                    text: "O₃ " + (root.hasAirQuality ? Math.round(Number(root.airQuality.ozone)) : "--")
                    font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary
                    horizontalAlignment: Text.AlignRight
                    Layout.fillWidth: true
                  }
                }
              }
            }
          }

          // Bottom Row: 5 Compact Telemetry Cards (Nem, Rüzgar, UV, Basınç, Yağış)
          RowLayout {
            id: detailsBottomRow
            anchors.top: detailsTopRow.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 7

            // 1. Humidity
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Row {
                  spacing: 4
                  Text { text: "󰖎"; font.pixelSize: 12; color: Style.accentCyan }
                  Text { text: "Nem"; font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium; color: Style.textMuted }
                }
                Item { Layout.fillHeight: true }
                Text {
                  text: root.hasData ? ("%" + root.current.humidity) : "--"
                  font.family: Style.fontDisplay; font.pixelSize: 16; font.weight: Font.Bold; color: Style.textPrimary
                  elide: Text.ElideRight; Layout.fillWidth: true
                }
                Text {
                  text: root.hasData ? root.humidityLevelText(root.current.humidity) : "—"
                  font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true
                }
              }
            }

            // 2. Wind
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Row {
                  spacing: 4
                  Text { text: "󰖝"; font.pixelSize: 12; color: Style.accent }
                  Text { text: "Rüzgar"; font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium; color: Style.textMuted }
                }
                Item { Layout.fillHeight: true }
                Text {
                  text: root.hasData ? (Math.round(root.current.wind_speed) + " " + root.windUnitLabel) : "--"
                  font.family: Style.fontDisplay; font.pixelSize: 14; font.weight: Font.Bold; color: Style.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true
                }
                Text {
                  text: root.hasData ? (root.current.wind_dir_label + " · " + root.current.wind_direction + "°") : "—"
                  font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true
                }
              }
            }

            // 3. UV Index
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Row {
                  spacing: 4
                  Text { text: "󰖙"; font.pixelSize: 12; color: Style.accentYellow }
                  Text { text: "UV"; font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium; color: Style.textMuted }
                }
                Item { Layout.fillHeight: true }
                Text {
                  text: root.hasData ? Number(root.current.uv_index || 0).toFixed(1) : "--"
                  font.family: Style.fontDisplay; font.pixelSize: 16; font.weight: Font.Bold; color: Style.textPrimary
                  elide: Text.ElideRight; Layout.fillWidth: true
                }
                Text {
                  text: root.hasData ? root.uvLevelText(root.current.uv_index) : "—"
                  font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true
                }
              }
            }

            // 4. Pressure
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Row {
                  spacing: 4
                  Text { text: "󰡴"; font.pixelSize: 12; color: Style.accentGreen }
                  Text { text: "Basınç"; font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium; color: Style.textMuted }
                }
                Item { Layout.fillHeight: true }
                Text {
                  text: root.hasData ? String(Math.round(root.current.pressure)) : "--"
                  font.family: Style.fontDisplay; font.pixelSize: 16; font.weight: Font.Bold; color: Style.textPrimary
                  elide: Text.ElideRight; Layout.fillWidth: true
                }
                Text {
                  text: root.hasData ? ("hPa · " + root.pressureLevelText(root.current.pressure)) : "—"
                  font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true
                }
              }
            }

            // 5. Precipitation
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.fillHeight: true
              radius: 13
              color: Style.surface
              border.color: Style.borderSubtle
              border.width: 1
              clip: true

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Row {
                  spacing: 4
                  Text { text: "󰖗"; font.pixelSize: 12; color: Style.accentCyan }
                  Text { text: "Yağış"; font.family: Style.fontDisplay; font.pixelSize: 10; font.weight: Font.Medium; color: Style.textMuted }
                }
                Item { Layout.fillHeight: true }
                Text {
                  text: root.hasData ? ("%" + root.current.precip_prob) : "--"
                  font.family: Style.fontDisplay; font.pixelSize: 16; font.weight: Font.Bold; color: Style.textPrimary
                  elide: Text.ElideRight; Layout.fillWidth: true
                }
                Text {
                  text: root.hasData ? (Number(root.current.precipitation || 0).toFixed(1) + " mm") : "—"
                  font.family: Style.fontText; font.pixelSize: 9; color: Style.textSecondary; elide: Text.ElideRight; Layout.fillWidth: true
                }
              }
            }
          }
        }
      }
    }

    // =========================================================================
    // 3. CITY SEARCH & SAVED CITIES MANAGER (showCityManager)
    // =========================================================================
    ColumnLayout {
      visible: root.showCityManager
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: 10

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 34
          radius: 17
          color: Style.surface
          border.color: citySearchInput.activeFocus ? Style.accent : Style.borderSubtle
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Text {
              text: "󰍉"
              font.pixelSize: 14
              color: citySearchInput.activeFocus ? Style.accent : Style.textMuted
            }

            Item {
              Layout.fillWidth: true
              Layout.fillHeight: true

              Text {
                visible: citySearchInput.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: "Şehir ara (örn. İzmir, İstanbul, Tokyo)..."
                font.family: Style.fontText
                font.pixelSize: 12
                color: Style.textMuted
              }

              TextInput {
                id: citySearchInput
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                font.family: Style.fontText
                font.pixelSize: 12
                color: Style.textPrimary
                selectionColor: Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35)
                clip: true

                onTextChanged: searchDebounce.restart()
                Keys.onEscapePressed: {
                  if (text.length > 0) {
                    text = ""
                  } else {
                    root.showCityManager = false
                  }
                }
              }
            }

            Text {
              visible: citySearchInput.text.length > 0
              text: "󰅖"
              font.pixelSize: 13
              color: Style.textMuted

              MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  citySearchInput.text = ""
                  citySearchInput.forceActiveFocus()
                }
              }
            }
          }
        }

        Rectangle {
          Layout.preferredHeight: 34
          Layout.preferredWidth: autoLocRow.implicitWidth + 18
          radius: 17
          color: autoLocMouse.containsMouse ? Style.surfaceHover : Style.surface
          border.color: Style.borderSubtle
          border.width: 1

          Row {
            id: autoLocRow
            anchors.centerIn: parent
            spacing: 5
            Text { text: "󰆤"; font.pixelSize: 13; color: Style.accentCyan; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "IP Konum"; font.family: Style.fontDisplay; font.pixelSize: 11; font.weight: Font.Medium; color: Style.textPrimary; anchors.verticalCenter: parent.verticalCenter }
          }

          MouseArea {
            id: autoLocMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (root.ipc) {
                root.ipc.detectWeatherLocation()
                root.showCityManager = false
                citySearchInput.text = ""
              }
            }
          }
        }
      }

      Text {
        text: citySearchInput.text.trim().length >= 2
          ? (root.isSearchingCities ? "Aranıyor..." : ("Arama Sonuçları (" + root.searchResults.length + ")"))
          : ("Kayıtlı Şehirler (" + root.savedCities.length + ")")
        font.family: Style.fontDisplay
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: Style.textMuted
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 14
        color: Style.surface
        border.color: Style.borderSubtle
        border.width: 1
        clip: true

        ListView {
          visible: citySearchInput.text.trim().length >= 2
          anchors.fill: parent
          anchors.margins: 6
          spacing: 4
          clip: true
          model: root.searchResults

          delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            height: 44
            radius: 10
            color: srMouse.containsMouse ? Style.surfaceHover : "transparent"

            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 10
              anchors.rightMargin: 10
              spacing: 10

              Text {
                text: "󰍎"
                font.pixelSize: 15
                color: Style.accent
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: modelData.name || ""
                  font.family: Style.fontDisplay
                  font.pixelSize: 12
                  font.weight: Font.DemiBold
                  color: Style.textPrimary
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Text {
                  text: {
                    let p = []
                    if (modelData.admin1 && modelData.admin1 !== modelData.name) p.push(modelData.admin1)
                    if (modelData.country) p.push(modelData.country)
                    return p.join(" · ")
                  }
                  font.family: Style.fontText
                  font.pixelSize: 10
                  color: Style.textMuted
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
              }

              Text {
                text: "Ekle"
                font.family: Style.fontDisplay
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Style.accent
              }
            }

            MouseArea {
              id: srMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.ipc) {
                  root.ipc.setWeatherCity(modelData)
                  citySearchInput.text = ""
                  root.showCityManager = false
                }
              }
            }
          }

          Text {
            visible: !root.isSearchingCities && root.searchResults.length === 0
            anchors.centerIn: parent
            text: "Eşleşen şehir bulunamadı"
            font.family: Style.fontText
            font.pixelSize: 12
            color: Style.textMuted
          }
        }

        ListView {
          visible: citySearchInput.text.trim().length < 2
          anchors.fill: parent
          anchors.margins: 6
          spacing: 4
          clip: true
          model: root.savedCities

          delegate: Rectangle {
            required property var modelData
            readonly property bool isActive: !!(root.activeCity && root.activeCity.id === modelData.id)

            width: ListView.view.width
            height: 46
            radius: 10
            color: isActive
              ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.14)
              : (scMouse.containsMouse ? Style.surfaceHover : "transparent")
            border.color: isActive ? Qt.rgba(Style.accent.r, Style.accent.g, Style.accent.b, 0.35) : "transparent"
            border.width: 1

            Behavior on color { ColorAnimation { duration: 120 } }

            MouseArea {
              id: scMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.ipc) {
                  if (!isActive) root.ipc.setWeatherCity(modelData.id)
                  root.showCityManager = false
                }
              }
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 12
              anchors.rightMargin: 10
              spacing: 10

              Text {
                text: isActive ? "󰄬" : (modelData.is_auto ? "󰆤" : "󰍎")
                font.pixelSize: 15
                color: isActive ? Style.accent : Style.textMuted
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  text: modelData.name || ""
                  font.family: Style.fontDisplay
                  font.pixelSize: 12
                  font.weight: isActive ? Font.DemiBold : Font.Medium
                  color: Style.textPrimary
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Text {
                  text: {
                    let p = []
                    if (modelData.admin1 && modelData.admin1 !== modelData.name) p.push(modelData.admin1)
                    if (modelData.country) p.push(modelData.country)
                    if (modelData.is_auto) p.push("Otomatik")
                    return p.join(" · ")
                  }
                  font.family: Style.fontText
                  font.pixelSize: 10
                  color: Style.textMuted
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
              }

              Rectangle {
                visible: root.savedCities.length > 1
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 12
                color: delMouse.containsMouse ? Qt.rgba(Style.accentRed.r, Style.accentRed.g, Style.accentRed.b, 0.18) : "transparent"
                z: 5

                Text {
                  anchors.centerIn: parent
                  text: "󰅖"
                  font.pixelSize: 12
                  color: delMouse.containsMouse ? Style.accentRed : Style.textMuted
                }

                MouseArea {
                  id: delMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (root.ipc) root.ipc.removeWeatherCity(modelData.id)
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
