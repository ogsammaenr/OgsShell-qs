package weather

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

// Storage handles atomic persistence for weather state/cache and reading weather config.
type Storage struct {
	stateFilePath  string
	configFilePath string
}

// NewStorage creates a storage instance targeting $XDG_CONFIG_HOME/ogsShell/.
func NewStorage() *Storage {
	configDir := os.Getenv("XDG_CONFIG_HOME")
	if configDir == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			home = "/home/excalibur"
		}
		configDir = filepath.Join(home, ".config")
	}

	ogsDir := filepath.Join(configDir, "ogsShell")
	_ = os.MkdirAll(ogsDir, 0755)

	return &Storage{
		stateFilePath:  filepath.Join(ogsDir, "weather_state.json"),
		configFilePath: filepath.Join(ogsDir, "config.json"),
	}
}

// NewStorageAtPaths creates a storage instance with custom paths (used by unit tests).
func NewStorageAtPaths(statePath, configPath string) *Storage {
	return &Storage{
		stateFilePath:  statePath,
		configFilePath: configPath,
	}
}

// FallbackIzmirCity returns the canonical İzmir fallback city used if IP geolocation fails.
func FallbackIzmirCity() WeatherCity {
	return WeatherCity{
		ID:        CanonicalCityID(38.4237, 27.1428),
		Name:      "İzmir",
		Admin1:    "İzmir",
		Country:   "Türkiye",
		Latitude:  38.4237,
		Longitude: 27.1428,
		Timezone:  "Europe/Istanbul",
		IsAuto:    true,
	}
}

// DefaultState creates a clean initial state before first network sync.
func DefaultState(cfg WeatherConfig) *WeatherState {
	izmir := FallbackIzmirCity()
	return &WeatherState{
		Timestamp:   0,
		LastUpdated: "",
		Unit:        cfg.Unit,
		WindUnit:    cfg.WindUnit,
		Syncing:     false,
		HasData:     false,
		ActiveCity:  izmir,
		SavedCities: []WeatherCity{izmir},
		Current: CurrentWeather{
			Condition:    "Yükleniyor...",
			Icon:         "󰖕",
			Category:     "partly_cloudy",
			IsDay:        true,
			WindDirLabel: "K",
		},
		Hourly: []HourlyForecast{},
		Daily:  []DailyForecast{},
	}
}

// LoadState reads cached weather state from disk.
// Returns (state, existedOnDisk, err).
func (s *Storage) LoadState(cfg WeatherConfig) (*WeatherState, bool, error) {
	data, err := os.ReadFile(s.stateFilePath)
	if err != nil {
		if os.IsNotExist(err) {
			return DefaultState(cfg), false, nil
		}
		return DefaultState(cfg), false, err
	}

	var st WeatherState
	if err := json.Unmarshal(data, &st); err != nil {
		return DefaultState(cfg), false, err
	}

	if st.ActiveCity.Name == "" || (st.ActiveCity.Latitude == 0 && st.ActiveCity.Longitude == 0) {
		izmir := FallbackIzmirCity()
		st.ActiveCity = izmir
		if len(st.SavedCities) == 0 {
			st.SavedCities = []WeatherCity{izmir}
		}
	}
	if st.ActiveCity.ID == "" {
		st.ActiveCity.ID = CanonicalCityID(st.ActiveCity.Latitude, st.ActiveCity.Longitude)
	}
	if len(st.SavedCities) == 0 {
		st.SavedCities = []WeatherCity{st.ActiveCity}
	}
	if st.Hourly == nil {
		st.Hourly = []HourlyForecast{}
	}
	if st.Daily == nil {
		st.Daily = []DailyForecast{}
	}
	if st.Unit == "" {
		st.Unit = cfg.Unit
	}
	if st.WindUnit == "" {
		st.WindUnit = cfg.WindUnit
	}
	st.Syncing = false

	return &st, true, nil
}

// SaveState atomically commits the weather state JSON to disk.
func (s *Storage) SaveState(state *WeatherState) error {
	if state == nil {
		return fmt.Errorf("cannot save nil weather state")
	}

	data, err := json.MarshalIndent(state, "", "  ")
	if err != nil {
		return fmt.Errorf("failed to marshal weather state: %w", err)
	}

	tmpFile := s.stateFilePath + ".tmp"
	if err := os.WriteFile(tmpFile, data, 0644); err != nil {
		return fmt.Errorf("failed to write temp weather state: %w", err)
	}

	if err := os.Rename(tmpFile, s.stateFilePath); err != nil {
		return fmt.Errorf("failed to rename temp weather state: %w", err)
	}

	return nil
}

// ConfigRoot matches the top-level "weather" section in config.json.
type ConfigRoot struct {
	Weather *struct {
		Enabled         *bool  `json:"enabled,omitempty"`
		Unit            string `json:"unit,omitempty"`
		WindUnit        string `json:"wind_unit,omitempty"`
		SyncIntervalMin int    `json:"sync_interval_min,omitempty"`
		AlertsEnabled   *bool  `json:"alerts_enabled,omitempty"`
	} `json:"weather,omitempty"`
}

// LoadConfig reads the weather configuration from $XDG_CONFIG_HOME/ogsShell/config.json.
func (s *Storage) LoadConfig() WeatherConfig {
	def := WeatherConfig{
		Enabled:         true,
		Unit:            "celsius",
		WindUnit:        "kmh",
		SyncIntervalMin: 30,
		AlertsEnabled:   false,
	}

	data, err := os.ReadFile(s.configFilePath)
	if err != nil {
		return def
	}

	var root ConfigRoot
	if err := json.Unmarshal(data, &root); err != nil || root.Weather == nil {
		return def
	}

	cfg := def
	if root.Weather.Enabled != nil {
		cfg.Enabled = *root.Weather.Enabled
	}
	if root.Weather.AlertsEnabled != nil {
		cfg.AlertsEnabled = *root.Weather.AlertsEnabled
	}
	unit := strings.ToLower(strings.TrimSpace(root.Weather.Unit))
	if unit == "celsius" || unit == "fahrenheit" {
		cfg.Unit = unit
	}
	wind := strings.ToLower(strings.TrimSpace(root.Weather.WindUnit))
	if wind == "kmh" || wind == "ms" {
		cfg.WindUnit = wind
	}
	if root.Weather.SyncIntervalMin >= 5 && root.Weather.SyncIntervalMin <= 1440 {
		cfg.SyncIntervalMin = root.Weather.SyncIntervalMin
	}

	return cfg
}
