package weather

import (
	"os"
	"path/filepath"
	"testing"
)

func TestMapWMOCodeAndWindDirection(t *testing.T) {
	cond, icon, cat := MapWMOCode(0, true)
	if cond != "Açık" || icon != "󰖙" || cat != "clear_day" {
		t.Fatalf("unexpected clear day mapping: %s %s %s", cond, icon, cat)
	}

	cond, icon, cat = MapWMOCode(0, false)
	if cond != "Açık" || icon != "󰖔" || cat != "clear_night" {
		t.Fatalf("unexpected clear night mapping: %s %s %s", cond, icon, cat)
	}

	cond, _, cat = MapWMOCode(95, true)
	if cond != "Gök Gürültülü Fırtına" || cat != "storm" {
		t.Fatalf("unexpected storm mapping: %s %s", cond, cat)
	}

	if got := WindDirectionLabel(0); got != "K" {
		t.Fatalf("expected K, got %s", got)
	}
	if got := WindDirectionLabel(90); got != "D" {
		t.Fatalf("expected D, got %s", got)
	}
	if got := WindDirectionLabel(225); got != "GB" {
		t.Fatalf("expected GB, got %s", got)
	}
	if got := WindDirectionLabel(315); got != "KB" {
		t.Fatalf("expected KB, got %s", got)
	}
}

func TestStorageConfigAndStateRoundTrip(t *testing.T) {
	tmpDir := t.TempDir()
	statePath := filepath.Join(tmpDir, "weather_state.json")
	cfgPath := filepath.Join(tmpDir, "config.json")

	st := NewStorageAtPaths(statePath, cfgPath)

	// Default config when missing
	cfg := st.LoadConfig()
	if !cfg.Enabled || cfg.Unit != "celsius" || cfg.WindUnit != "kmh" || cfg.SyncIntervalMin != 30 {
		t.Fatalf("unexpected default config: %+v", cfg)
	}

	// Custom config
	rawCfg := `{"weather": {"enabled": true, "unit": "fahrenheit", "wind_unit": "ms", "sync_interval_min": 45}}`
	if err := os.WriteFile(cfgPath, []byte(rawCfg), 0644); err != nil {
		t.Fatal(err)
	}
	cfg = st.LoadConfig()
	if cfg.Unit != "fahrenheit" || cfg.WindUnit != "ms" || cfg.SyncIntervalMin != 45 {
		t.Fatalf("unexpected parsed config: %+v", cfg)
	}

	// Missing state -> existed == false & İzmir fallback
	loaded, existed, err := st.LoadState(cfg)
	if err != nil {
		t.Fatal(err)
	}
	if existed {
		t.Fatalf("expected existed=false on first boot")
	}
	if loaded.ActiveCity.Name != "İzmir" {
		t.Fatalf("expected İzmir fallback, got %s", loaded.ActiveCity.Name)
	}

	// Save & reload
	loaded.HasData = true
	loaded.Current.Temperature = 22.5
	if err := st.SaveState(loaded); err != nil {
		t.Fatal(err)
	}

	reloaded, existed, err := st.LoadState(cfg)
	if err != nil {
		t.Fatal(err)
	}
	if !existed || !reloaded.HasData || reloaded.Current.Temperature != 22.5 {
		t.Fatalf("unexpected reloaded state: existed=%v state=%+v", existed, reloaded)
	}
}

func TestParseOpenMeteoResponse(t *testing.T) {
	sample := `{
		"timezone": "Europe/Istanbul",
		"current": {
			"time": "2026-12-04T15:00",
			"temperature_2m": 19.4,
			"relative_humidity_2m": 58,
			"apparent_temperature": 18.9,
			"is_day": 1,
			"precipitation": 0.2,
			"weather_code": 2,
			"surface_pressure": 1016.8,
			"wind_speed_10m": 12.6,
			"wind_direction_10m": 315
		},
		"hourly": {
			"time": ["2026-12-04T14:00", "2026-12-04T15:00", "2026-12-04T16:00"],
			"temperature_2m": [18.5, 19.4, 18.8],
			"precipitation_probability": [5, 20, 35],
			"weather_code": [1, 2, 61],
			"is_day": [1, 1, 1]
		},
		"daily": {
			"time": ["2026-12-04", "2026-12-05"],
			"weather_code": [2, 61],
			"temperature_2m_max": [21.0, 17.5],
			"temperature_2m_min": [12.3, 10.1],
			"sunrise": ["2026-12-04T07:58", "2026-12-05T07:59"],
			"sunset": ["2026-12-04T17:44", "2026-12-05T17:44"],
			"uv_index_max": [3.8, 2.4],
			"precipitation_probability_max": [35, 80]
		}
	}`

	cur, hourly, daily, tz, err := parseOpenMeteoResponse([]byte(sample))
	if err != nil {
		t.Fatal(err)
	}
	if tz != "Europe/Istanbul" {
		t.Fatalf("unexpected timezone: %s", tz)
	}
	if cur.Temperature != 19.4 || cur.Condition != "Parçalı Bulutlu" || cur.PrecipProb != 20 || cur.Sunrise != "07:58" || cur.TempMax != 21.0 {
		t.Fatalf("unexpected current weather: %+v", cur)
	}
	if len(hourly) != 2 || hourly[0].Time != "15:00" || hourly[1].Time != "16:00" {
		t.Fatalf("expected 2 hourly items starting at 15:00, got %+v", hourly)
	}
	if len(daily) != 2 || daily[0].DayLabel != "Bugün" || daily[1].DayLabel != "Yarın" {
		t.Fatalf("unexpected daily items: %+v", daily)
	}
}

func TestAirQualityAndSmartAlerts(t *testing.T) {
	aqRaw := `{"current": {"european_aqi": 34, "pm2_5": 11.44, "pm10": 18.2, "ozone": 62.7}}`
	aq, err := parseOpenMeteoAirQualityResponse([]byte(aqRaw))
	if err != nil {
		t.Fatal(err)
	}
	if !aq.Available || aq.EuropeanAQI != 34 || aq.Level != "Makul" || aq.Category != "fair" || aq.PM25 != 11.4 {
		t.Fatalf("unexpected AQI result: %+v", aq)
	}

	city := FallbackIzmirCity()
	dryCurrent := CurrentWeather{WeatherCode: 2, Category: "partly_cloudy"}
	rainyCurrent := CurrentWeather{WeatherCode: 63, Category: "rain"}

	// Storm incoming
	stormAlert := EvaluateWeatherAlert(city, dryCurrent, []HourlyForecast{
		{Time: "16:00", WeatherCode: 2, PrecipProb: 15},
		{Time: "17:00", WeatherCode: 95, PrecipProb: 85},
	})
	if stormAlert == nil || stormAlert.Kind != "storm" {
		t.Fatalf("expected storm alert, got %+v", stormAlert)
	}

	// Rain incoming while dry
	rainAlert := EvaluateWeatherAlert(city, dryCurrent, []HourlyForecast{
		{Time: "16:00", WeatherCode: 2, PrecipProb: 10},
		{Time: "17:00", WeatherCode: 61, PrecipProb: 75},
	})
	if rainAlert == nil || rainAlert.Kind != "rain" {
		t.Fatalf("expected rain alert, got %+v", rainAlert)
	}

	// Already raining -> should not spam rain alert
	noAlert := EvaluateWeatherAlert(city, rainyCurrent, []HourlyForecast{
		{Time: "16:00", WeatherCode: 63, PrecipProb: 80},
		{Time: "17:00", WeatherCode: 63, PrecipProb: 85},
	})
	if noAlert != nil {
		t.Fatalf("expected nil alert when already raining, got %+v", noAlert)
	}
}
