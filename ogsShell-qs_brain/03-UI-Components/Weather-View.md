---
title: "Weather App View & Surface Widgets"
type: ui-component
tags:
  - ui/weather
  - ui/control-center
  - ui/lockscreen
  - quickshell/qml
  - apple-hig
status: active
---

# Weather App View & Surface Widgets

Embedded Apple HIG-inspired weather application hosted as a lazy-loaded sub-view inside `[[Control-Center-Widget]]` (`WeatherView.qml`), paired with live Control Center grid tiles and a compact `[[Lock-Screen-Component]]` indicator beneath the date.

> [!NOTE]
> The weather app opens exclusively via the Control Center `weather` tile or the `ogsshell weather` CLI command (`toggle_weather` / `open_weather`). Per user design directives, no weather indicator is displayed during Dynamic Island `IDLE` or `HOVER` states.

## File Locations

* **Full Weather Sub-App:** `shell/components/widgets/controlcenter/views/WeatherView.qml`
* **Router Registration:** `shell/components/widgets/controlcenter/ControlCenterView.qml` (`currentView === "WEATHER"`, preferred island size `548×440`)
* **Control Center Live Tile:** `shell/components/widgets/controlcenter/ControlCenterTile.qml` (`widgetId === "weather"`, `1×1`, `w×1`, and `w×2` responsive layouts)
* **Lock Screen Compact/Detailed Indicator:** `shell/components/lockscreen/LockScreenSurface.qml` (beneath `dateLabel`, controlled by `Config.lockscreenShowWeather` & `Config.lockscreenWeatherStyle`)
* **Settings App Integration:** `settings_app/pages/LockScreenPage.qml` (live preview, visibility toggle, and `compact`/`detailed` style picker) & `settings_app/pages/SystemPage.qml` (background service toggle, smart rain/storm alerts toggle, °C/°F unit, km/s vs m/s wind unit, refresh interval, IP location & manual sync)

## UI Architecture (`WeatherView.qml`)

1. **Header (`CCViewHeader`):**
   - Circular back button (`󰅁`) returning to `ControlCenterMain`.
   - Active city title + last updated timestamp subtitle.
   - Trailing actions: City selector/search button (`󰍉 Şehirler`) and spin-animated manual refresh button (`󰑐`).
2. **Animated Atmospheric Hero Card:**
   - Condition-tinted subtle gradient blended with `[[Style-Design-Tokens]]` plus a lightweight 30fps `Canvas` atmospheric overlay (`clear_day` sun corona & warm motes, `clear_night` twinkling stars, `cloudy`/`fog` drifting mist wisps, `rain` slanted falling streaks, `snow` swaying snowflakes, `storm` rain + subtle lightning pulse; auto-paused in Game Mode).
   - Nerd Font weather glyph, bold current temperature, Turkish weather condition string, feels-like temperature, color-coded European AQI micro-badge, and daily `Y / D` range.
3. **Segmented Content Tabs (`CCSegmentedControl`):**
   - **Saatlik (24h):** Horizontally scrollable (wheel-friendly) hourly cards synced with an interactive `Canvas` temperature trend curve featuring hover crosshair scrubbing and a floating tooltip pill (`Saat · İkon · Sıcaklık · Yağış %`).
   - **7 Günlük:** Seven-day forecast rows with Turkish weekday labels, icons, precipitation badges, and proportional min-max temperature range bars.
   - **Detaylar:** Top row features an **Animated Sun Arc** `Canvas` (horizon baseline, golden daylight path, glowing sun orb, sunrise/sunset & daylight length) paired with an **Air Quality (AQI)** card (European AQI score, colored level pill, 5-stop spectrum gauge, `PM2.5`, `PM10`, `O₃`); bottom row features 5 compact metric tiles (Humidity, Wind + Direction, UV Index, Pressure, Precipitation).
4. **City Search & Saved Cities Manager:**
   - Triggered from the header `Şehirler` button.
   - Debounced live search input (`search_weather_cities` via Open-Meteo Geocoding API) using Wayland `WlrKeyboardFocus.OnDemand`.
   - One-click IP auto-location button (`detect_weather_location`).
   - Saved cities list with instant switching and deletion.

## Lock Screen Integration

Inside `[[Lock-Screen-Component]]`, directly beneath the uppercase `dateLabel`, a minimal translucent row (`Config.lockscreenShowWeather`) renders the active weather glyph, temperature, condition, and city name (`󰖕 21° · Parçalı Bulutlu · İzmir`) with matching soft drop shadow. Toggling `lockscreen.show_weather` in `[[Settings-Application-Component]]` (`LockScreenPage.qml`) hot-reloads both the preview and live lock screen immediately.

## Connected Services & Specs

* Go Backend Service: `[[Weather-Service]]`
* IPC Client: `[[Daemon-IPC-Client]]`
* Control Center Suite: `[[Control-Center-Widget]]`
* Lock Screen Component: `[[Lock-Screen-Component]]`
* Dynamic Island Component: `[[Dynamic-Island-Component]]`
* Configuration System: `[[Configuration-System-Spec]]`
* Design Tokens: `[[Style-Design-Tokens]]`
