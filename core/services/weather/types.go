package weather

import (
	"fmt"
	"math"
	"strings"
	"time"
)

// WeatherConfig represents user settings under config.json -> "weather".
type WeatherConfig struct {
	Enabled         bool   `json:"enabled"`
	Unit            string `json:"unit"`              // "celsius" | "fahrenheit"
	WindUnit        string `json:"wind_unit"`         // "kmh" | "ms"
	SyncIntervalMin int    `json:"sync_interval_min"` // default: 30
	AlertsEnabled   bool   `json:"alerts_enabled"`    // opt-in smart rain/storm alerts
}

// AirQuality holds European AQI and pollutant readings from Open-Meteo Air Quality API.
type AirQuality struct {
	Available   bool    `json:"available"`
	EuropeanAQI int     `json:"european_aqi"`
	PM25        float64 `json:"pm2_5"`
	PM10        float64 `json:"pm10"`
	Ozone       float64 `json:"ozone"`
	Level       string  `json:"level"`    // İyi | Makul | Orta | Kötü | Çok Kötü | Tehlikeli
	Category    string  `json:"category"` // good | fair | moderate | poor | very_poor | extremely_poor
}

// WeatherAlert represents a smart incoming rain/snow/storm warning notification.
type WeatherAlert struct {
	Kind    string `json:"kind"` // "storm" | "rain" | "snow"
	City    string `json:"city"`
	Summary string `json:"summary"`
	Body    string `json:"body"`
	Icon    string `json:"icon"`
	Urgency string `json:"urgency"`
}

// WeatherCity represents a geographic location with coordinates.
type WeatherCity struct {
	ID        string  `json:"id"`
	Name      string  `json:"name"`
	Admin1    string  `json:"admin1,omitempty"`
	Country   string  `json:"country"`
	Latitude  float64 `json:"latitude"`
	Longitude float64 `json:"longitude"`
	Timezone  string  `json:"timezone,omitempty"`
	IsAuto    bool    `json:"is_auto,omitempty"`
}

// CanonicalCityID builds a stable rounded coordinate ID for deduplication.
func CanonicalCityID(lat, lon float64) string {
	return fmt.Sprintf("%.4f,%.4f", lat, lon)
}

// CurrentWeather holds current weather telemetry and today's summary bounds.
type CurrentWeather struct {
	Temperature         float64 `json:"temperature"`
	ApparentTemperature float64 `json:"apparent_temperature"`
	Humidity            int     `json:"humidity"`
	WindSpeed           float64 `json:"wind_speed"`
	WindDirection       int     `json:"wind_direction"`
	WindDirLabel        string  `json:"wind_dir_label"`
	Pressure            float64 `json:"pressure"`
	Precipitation       float64 `json:"precipitation"`
	PrecipProb          int     `json:"precip_prob"`
	UVIndex             float64 `json:"uv_index"`
	WeatherCode         int     `json:"weather_code"`
	Condition           string  `json:"condition"`
	Icon                string  `json:"icon"`
	Category            string  `json:"category"` // clear_day | clear_night | partly_cloudy | cloudy | fog | rain | snow | storm
	IsDay               bool    `json:"is_day"`
	TempMax             float64 `json:"temp_max"`
	TempMin             float64 `json:"temp_min"`
	Sunrise             string  `json:"sunrise"`
	Sunset              string  `json:"sunset"`
}

// HourlyForecast represents a single upcoming hourly forecast slot.
type HourlyForecast struct {
	Time        string  `json:"time"`      // "15:00"
	FullTime    string  `json:"full_time"` // "2026-12-04T15:00"
	Temperature float64 `json:"temperature"`
	WeatherCode int     `json:"weather_code"`
	Icon        string  `json:"icon"`
	PrecipProb  int     `json:"precip_prob"`
	IsDay       bool    `json:"is_day"`
}

// DailyForecast represents one day in the 7-day forecast.
type DailyForecast struct {
	Date        string  `json:"date"`      // "2026-12-04"
	DayLabel    string  `json:"day_label"` // "Bugün" | "Yarın" | "Pzt" ...
	WeatherCode int     `json:"weather_code"`
	Condition   string  `json:"condition"`
	Icon        string  `json:"icon"`
	TempMax     float64 `json:"temp_max"`
	TempMin     float64 `json:"temp_min"`
	PrecipProb  int     `json:"precip_prob"`
	UVIndexMax  float64 `json:"uv_index_max"`
	Sunrise     string  `json:"sunrise"`
	Sunset      string  `json:"sunset"`
}

// WeatherState is the persisted and IPC-broadcast weather snapshot.
type WeatherState struct {
	Timestamp   int64            `json:"timestamp"`
	LastUpdated string           `json:"last_updated"`
	Unit        string           `json:"unit"`
	WindUnit    string           `json:"wind_unit"`
	Syncing     bool             `json:"syncing"`
	HasData     bool             `json:"has_data"`
	Error       string           `json:"error,omitempty"`
	ActiveCity  WeatherCity      `json:"active_city"`
	SavedCities []WeatherCity    `json:"saved_cities"`
	Current     CurrentWeather   `json:"current"`
	AirQuality  AirQuality       `json:"air_quality"`
	Hourly      []HourlyForecast `json:"hourly"`
	Daily       []DailyForecast  `json:"daily"`
}

// CitySearchResultPayload is broadcast in response to search_weather_cities.
type CitySearchResultPayload struct {
	Query   string        `json:"query"`
	Results []WeatherCity `json:"results"`
	Error   string        `json:"error,omitempty"`
}

// MapWMOCode converts Open-Meteo WMO weather codes into Turkish condition text,
// Nerd Font Material Design weather glyph, and atmospheric UI category.
func MapWMOCode(code int, isDay bool) (condition string, icon string, category string) {
	switch code {
	case 0:
		if isDay {
			return "Açık", "󰖙", "clear_day"
		}
		return "Açık", "󰖔", "clear_night"
	case 1:
		if isDay {
			return "Az Bulutlu", "󰖕", "partly_cloudy"
		}
		return "Az Bulutlu", "󰼱", "clear_night"
	case 2:
		if isDay {
			return "Parçalı Bulutlu", "󰖕", "partly_cloudy"
		}
		return "Parçalı Bulutlu", "󰼱", "partly_cloudy"
	case 3:
		return "Çok Bulutlu", "󰖐", "cloudy"
	case 45, 48:
		return "Sisli", "󰖑", "fog"
	case 51:
		return "Hafif Çiseleme", "󰖗", "rain"
	case 53, 55:
		return "Çiseleme", "󰖗", "rain"
	case 56, 57:
		return "Dondurucu Çiseleme", "󰙿", "rain"
	case 61:
		return "Hafif Yağmurlu", "󰖗", "rain"
	case 63:
		return "Yağmurlu", "󰖗", "rain"
	case 65:
		return "Şiddetli Yağmur", "󰖖", "rain"
	case 66, 67:
		return "Dondurucu Yağmur", "󰙿", "rain"
	case 71:
		return "Hafif Kar Yağışlı", "󰖘", "snow"
	case 73:
		return "Kar Yağışlı", "󰖘", "snow"
	case 75:
		return "Yoğun Kar Yağışı", "󰼶", "snow"
	case 77:
		return "Kar Tanesi", "󰖘", "snow"
	case 80:
		return "Hafif Sağanak", "󰖗", "rain"
	case 81:
		return "Sağanak Yağış", "󰖖", "rain"
	case 82:
		return "Şiddetli Sağanak", "󰖖", "rain"
	case 85, 86:
		return "Kar Sağanağı", "󰼶", "snow"
	case 95:
		return "Gök Gürültülü Fırtına", "󰙾", "storm"
	case 96, 99:
		return "Dolu ve Fırtına", "󰙾", "storm"
	default:
		if isDay {
			return "Parçalı Bulutlu", "󰖕", "partly_cloudy"
		}
		return "Bulutlu", "󰖐", "cloudy"
	}
}

// WindDirectionLabel converts compass degrees (0-360) to Turkish 8-point cardinal label.
func WindDirectionLabel(degrees int) string {
	dirs := []string{"K", "KD", "D", "GD", "G", "GB", "B", "KB"}
	norm := ((degrees % 360) + 360) % 360
	idx := int(math.Round(float64(norm)/45.0)) % 8
	return dirs[idx]
}

// TurkishDayLabel formats a YYYY-MM-DD date string into Bugün / Yarın / short weekday.
func TurkishDayLabel(dateStr string, dayIndex int) string {
	if dayIndex == 0 {
		return "Bugün"
	}
	if dayIndex == 1 {
		return "Yarın"
	}
	t, err := time.Parse("2006-01-02", dateStr)
	if err != nil {
		return dateStr
	}
	weekdays := []string{"Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt"}
	return weekdays[int(t.Weekday())]
}

// ExtractHHMM extracts "HH:MM" from an ISO timestamp like "2026-12-04T07:32".
func ExtractHHMM(isoStr string) string {
	if idx := strings.Index(isoStr, "T"); idx >= 0 && len(isoStr) >= idx+6 {
		return isoStr[idx+1 : idx+6]
	}
	if len(isoStr) >= 5 {
		return isoStr[:5]
	}
	return isoStr
}

// MapEuropeanAQI converts a European AQI index into a Turkish severity label and UI category.
func MapEuropeanAQI(aqi int) (level string, category string) {
	switch {
	case aqi <= 20:
		return "İyi", "good"
	case aqi <= 40:
		return "Makul", "fair"
	case aqi <= 60:
		return "Orta", "moderate"
	case aqi <= 80:
		return "Kötü", "poor"
	case aqi <= 100:
		return "Çok Kötü", "very_poor"
	default:
		return "Tehlikeli", "extremely_poor"
	}
}

// EvaluateWeatherAlert checks upcoming 1-2 hour slots for newly arriving storm, snow, or rain.
func EvaluateWeatherAlert(city WeatherCity, current CurrentWeather, hourly []HourlyForecast) *WeatherAlert {
	if len(hourly) < 2 {
		return nil
	}

	limit := 3
	if len(hourly) < limit {
		limit = len(hourly)
	}
	upcoming := hourly[1:limit]

	// Priority 1: Incoming thunderstorm when not currently storming
	if current.WeatherCode < 95 {
		for _, h := range upcoming {
			if h.WeatherCode >= 95 {
				return &WeatherAlert{
					Kind:    "storm",
					City:    city.Name,
					Summary: fmt.Sprintf("Fırtına Uyarısı · %s", city.Name),
					Body:    fmt.Sprintf("Saat %s itibarıyla gök gürültülü fırtına bekleniyor (%%%d).", h.Time, h.PrecipProb),
					Icon:    "weather-storm",
					Urgency: "normal",
				}
			}
		}
	}

	// Priority 2: Incoming rain or snow when currently dry
	if current.Category != "rain" && current.Category != "snow" && current.Category != "storm" {
		for _, h := range upcoming {
			cond, _, cat := MapWMOCode(h.WeatherCode, h.IsDay)
			if cat == "snow" {
				return &WeatherAlert{
					Kind:    "snow",
					City:    city.Name,
					Summary: fmt.Sprintf("Kar Yağışı Yaklaşıyor · %s", city.Name),
					Body:    fmt.Sprintf("Saat %s civarında %s bekleniyor (%%%d).", h.Time, strings.ToLower(cond), h.PrecipProb),
					Icon:    "weather-snow",
					Urgency: "normal",
				}
			}
			if cat == "rain" || h.PrecipProb >= 60 {
				return &WeatherAlert{
					Kind:    "rain",
					City:    city.Name,
					Summary: fmt.Sprintf("Yağmur Yaklaşıyor · %s", city.Name),
					Body:    fmt.Sprintf("Saat %s civarında yağış bekleniyor (%%%d). Şemsiyeni unutma.", h.Time, h.PrecipProb),
					Icon:    "weather-showers",
					Urgency: "normal",
				}
			}
		}
	}

	return nil
}
