---
title: "Weather Forecast & Geocoding Service (Go Daemon)"
type: service
tags:
  - weather/forecast
  - go/daemon
  - offline-first
  - open-meteo
status: active
---

# Weather Forecast & Geocoding Service (Go Daemon)

Go daemon subsystem responsible for periodic background weather synchronization, IP-based initial geolocation (with İzmir fallback), city geocoding search, multi-city management, atomic disk caching, and Unix Domain Socket IPC broadcasting.

> [!NOTE]
> Modeled directly after `[[Currency-Service]]`, the Weather Service runs zero external scripts and persists both saved cities and cached forecast payloads atomically to `$XDG_CONFIG_HOME/ogsShell/weather_state.json`.

## Purpose & Architecture

1. **Zero-Key Open-Meteo Telemetry:**
   - **Forecast API (`https://api.open-meteo.com/v1/forecast`):** Fetches current telemetry (temperature, apparent temperature, relative humidity, precipitation, WMO weather code, day/night flag, surface pressure, wind speed & direction), next 24-hour hourly forecast (temperature, WMO code, precipitation probability, day/night), and 7-day daily forecast (min/max temperatures, WMO code, precipitation probability max, UV index max, sunrise, sunset).
   - **Air Quality API (`https://air-quality-api.open-meteo.com/v1/air-quality`):** Fetched concurrently with forecast data to provide European AQI, `PM2.5`, `PM10`, and Ozone (`O₃`) with localized Turkish severity levels (`İyi`, `Makul`, `Orta`, `Kötü`, `Çok Kötü`, `Tehlikeli`).
   - **Geocoding API (`https://geocoding-api.open-meteo.com/v1/search`):** Live city search with Turkish (`language=tr`) localization returning city name, administrative region, country, coordinates, and timezone.
2. **Initial Location Auto-Detection & Fallback:**
   - On cold first boot with no saved cities, queries lightweight IP geolocation endpoints (`ipwho.is` with `ip-api.com` fallback).
   - If offline or geolocation fails, falls back gracefully to **İzmir, Türkiye** (`38.4237, 27.1428`).
   - Users can search, add, switch, remove cities, or re-trigger IP detection at any time.
3. **Configurable Background Scheduler & Smart Alerts:**
   - Reads `weather` configuration from `$XDG_CONFIG_HOME/ogsShell/config.json` (`enabled`, `unit`: `"celsius"`/`"fahrenheit"`, `wind_unit`: `"kmh"`/`"ms"`, `sync_interval_min`: default `30`, `alerts_enabled`: default `false`).
   - When `alerts_enabled` is true, inspects upcoming 1–2 hour slots for newly arriving thunderstorms, snow, or high-probability rain (`>= 60%`) and dispatches one-shot notifications (with a 3-hour per-city anti-spam cooldown) through `[[Notification-Service]]` (respecting DND & history).
   - Supports dynamic ticker reload via `reload_weather_config` and immediate manual refresh via `refresh_weather`.

## Go Implementation Details

* **Source Directory:** `core/services/weather/`
  * `types.go`: Domain structs (`WeatherState`, `WeatherCity`, `CurrentWeather`, `HourlyForecast`, `DailyForecast`, `CitySearchResult`, `WeatherConfig`, WMO condition mapping).
  * `storage.go`: Atomic disk persistence for `$XDG_CONFIG_HOME/ogsShell/weather_state.json` and `config.json` weather settings reader.
  * `manager.go`: `WeatherManager` interface, `DefaultWeatherManager` implementation, HTTP clients for Open-Meteo Forecast/Geocoding and IP geolocation, background scheduler, and thread-safe state management.
  * `weather_test.go`: Unit tests for WMO condition mapping, config parsing, atomic storage, city CRUD, and Open-Meteo JSON parsing.

### Socket Event Broadcast Schema

When weather data or saved cities change, the service broadcasts `weather_update` over `[[IPC-Socket-Schema]]`:

```json
{
  "type": "weather_update",
  "payload": {
    "timestamp": 1789394849,
    "last_updated": "16:30",
    "unit": "celsius",
    "wind_unit": "kmh",
    "active_city": {
      "id": "38.4237,27.1428",
      "name": "İzmir",
      "admin1": "İzmir",
      "country": "Türkiye",
      "latitude": 38.4237,
      "longitude": 27.1428,
      "timezone": "Europe/Istanbul",
      "is_auto": true
    },
    "saved_cities": [ ... ],
    "current": {
      "temperature": 21.4,
      "apparent_temperature": 20.8,
      "humidity": 54,
      "wind_speed": 14.2,
      "wind_direction": 315,
      "wind_dir_label": "KB",
      "pressure": 1015.4,
      "precipitation": 0.0,
      "precip_prob": 10,
      "uv_index": 5.2,
      "weather_code": 2,
      "condition": "Parçalı Bulutlu",
      "icon": "󰖕",
      "category": "partly_cloudy",
      "is_day": true,
      "temp_max": 24.1,
      "temp_min": 14.8,
      "sunrise": "06:42",
      "sunset": "19:51"
    },
    "air_quality": {
      "available": true,
      "european_aqi": 28,
      "pm2_5": 9.4,
      "pm10": 15.8,
      "ozone": 58.0,
      "level": "Makul",
      "category": "fair"
    },
    "hourly": [
      {
        "time": "17:00",
        "temperature": 21.0,
        "weather_code": 2,
        "icon": "󰖕",
        "precip_prob": 10,
        "is_day": true
      }
    ],
    "daily": [
      {
        "date": "2026-12-04",
        "day_label": "Bugün",
        "weather_code": 2,
        "condition": "Parçalı Bulutlu",
        "icon": "󰖕",
        "temp_max": 24.1,
        "temp_min": 14.8,
        "precip_prob": 15,
        "uv_index_max": 5.2,
        "sunrise": "06:42",
        "sunset": "19:51"
      }
    ]
  }
}
```

### Supported RPC Actions

1. `get_weather`: Broadcasts current cached `WeatherState`.
2. `refresh_weather` / `sync_weather`: Forces an immediate asynchronous Open-Meteo sync for the active city.
3. `search_weather_cities`: Queries Open-Meteo Geocoding API (`{"query": "..."}`) and broadcasts `weather_city_search_results`.
4. `set_weather_city`: Switches active city by ID (or adds + activates a new city payload) and refreshes forecast.
5. `add_weather_city`: Adds a city to `saved_cities` and optionally activates it.
6. `remove_weather_city`: Removes a saved city by ID (preserves at least one city).
7. `detect_weather_location`: Re-runs IP geolocation (falling back to İzmir if unavailable) and activates the detected city.
8. `reload_weather_config`: Reloads `weather` config from `config.json`, restarts scheduler ticker if interval changed, and refreshes if unit changed.
9. `toggle_weather` / `open_weather`: Shortcut IPC triggers forwarding to `[[Dynamic-Island-Component]]` (`WEATHER` view).

## Related Documentation

* Weather UI Component: `[[Weather-View]]`
* Control Center Suite: `[[Control-Center-Widget]]`
* Lock Screen Component: `[[Lock-Screen-Component]]`
* Configuration Specification: `[[Configuration-System-Spec]]`
* Backend Endpoints Reference: `[[Backend-Endpoints-Reference]]`
* Socket IPC Schema: `[[IPC-Socket-Schema]]`
* Master Architecture: `[[System-Architecture]]`
