package weather

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"math"
	"net/http"
	"net/url"
	"ogsShell/core/logger"
	"strings"
	"sync"
	"time"
)

// WeatherManager defines all operations for the weather forecast & geocoding subsystem.
type WeatherManager interface {
	Start(ctx context.Context)
	Close() error
	GetState() *WeatherState
	GetConfig() WeatherConfig
	Refresh(ctx context.Context) error
	SearchCities(ctx context.Context, query string) ([]WeatherCity, error)
	SetActiveCity(ctx context.Context, city WeatherCity) error
	SetActiveCityByID(ctx context.Context, id string) error
	AddCity(ctx context.Context, city WeatherCity, activate bool) error
	RemoveCity(ctx context.Context, id string) error
	DetectLocation(ctx context.Context) error
	ReloadConfig() error
	SetUpdateCallback(cb func(state *WeatherState))
	SetAlertCallback(cb func(alert WeatherAlert))
}

// DefaultWeatherManager is the standard Open-Meteo backed implementation.
type DefaultWeatherManager struct {
	storage       *Storage
	httpClient    *http.Client
	state         *WeatherState
	config        WeatherConfig
	existedOnDisk bool
	mu            sync.RWMutex
	updateCb      func(state *WeatherState)
	alertCb       func(alert WeatherAlert)
	lastAlertKey  string
	lastAlertTime time.Time
	stopChan      chan struct{}
	reloadChan    chan struct{}
	log           *slog.Logger
}

// NewDefaultWeatherManager initializes the weather service and loads cached state.
func NewDefaultWeatherManager() (*DefaultWeatherManager, error) {
	storage := NewStorage()
	return newManagerWithStorage(storage), nil
}

func newManagerWithStorage(storage *Storage) *DefaultWeatherManager {
	cfg := storage.LoadConfig()
	st, existed, _ := storage.LoadState(cfg)

	return &DefaultWeatherManager{
		storage: storage,
		httpClient: &http.Client{
			Timeout: 10 * time.Second,
		},
		state:         st,
		config:        cfg,
		existedOnDisk: existed,
		stopChan:      make(chan struct{}),
		reloadChan:    make(chan struct{}, 1),
		log:           logger.Module("WEATHER"),
	}
}

// SetUpdateCallback registers the IPC broadcast callback.
func (m *DefaultWeatherManager) SetUpdateCallback(cb func(state *WeatherState)) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.updateCb = cb
}

// SetAlertCallback registers the callback invoked when a smart rain/storm alert triggers.
func (m *DefaultWeatherManager) SetAlertCallback(cb func(alert WeatherAlert)) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.alertCb = cb
}

// GetState returns a deep copy of the current weather snapshot.
func (m *DefaultWeatherManager) GetState() *WeatherState {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return cloneWeatherState(m.state)
}

// GetConfig returns the active weather configuration.
func (m *DefaultWeatherManager) GetConfig() WeatherConfig {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return m.config
}

func cloneWeatherState(src *WeatherState) *WeatherState {
	if src == nil {
		return nil
	}
	cp := *src
	cp.SavedCities = make([]WeatherCity, len(src.SavedCities))
	copy(cp.SavedCities, src.SavedCities)
	cp.Hourly = make([]HourlyForecast, len(src.Hourly))
	copy(cp.Hourly, src.Hourly)
	cp.Daily = make([]DailyForecast, len(src.Daily))
	copy(cp.Daily, src.Daily)
	return &cp
}

func (m *DefaultWeatherManager) broadcast() {
	m.mu.RLock()
	cb := m.updateCb
	snapshot := cloneWeatherState(m.state)
	m.mu.RUnlock()

	if cb != nil && snapshot != nil {
		cb(snapshot)
	}
}

// Start broadcasts cached state, runs initial IP detection (if first boot) or stale refresh,
// and launches the dynamic periodic background refresh loop.
func (m *DefaultWeatherManager) Start(ctx context.Context) {
	m.broadcast()

	m.mu.RLock()
	existed := m.existedOnDisk
	cfg := m.config
	ts := m.state.Timestamp
	hasData := m.state.HasData
	hasAQI := m.state.AirQuality.Available
	m.mu.RUnlock()

	intervalSec := int64(cfg.SyncIntervalMin * 60)
	if intervalSec <= 0 {
		intervalSec = 1800
	}

	// First-ever launch (no weather_state.json): detect IP location with İzmir fallback
	if !existed {
		go func() {
			initCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
			defer cancel()
			if err := m.DetectLocation(initCtx); err != nil {
				m.log.Warn("İlk konum tespiti/senkronizasyon uyarısı", "err", err)
			}
		}()
	} else if !hasData || !hasAQI || (time.Now().Unix()-ts > intervalSec) {
		go func() {
			syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
			defer cancel()
			if err := m.Refresh(syncCtx); err != nil {
				m.log.Warn("Başlangıç hava durumu yenileme hatası", "err", err)
			}
		}()
	}

	// Background periodic scheduler (dynamically responds to ReloadConfig interval updates)
	go func() {
		getInterval := func() time.Duration {
			m.mu.RLock()
			mins := m.config.SyncIntervalMin
			m.mu.RUnlock()
			if mins < 5 {
				mins = 30
			}
			return time.Duration(mins) * time.Minute
		}

		ticker := time.NewTicker(getInterval())
		defer ticker.Stop()

		for {
			select {
			case <-ctx.Done():
				return
			case <-m.stopChan:
				return
			case <-m.reloadChan:
				ticker.Reset(getInterval())
			case <-ticker.C:
				m.mu.RLock()
				enabled := m.config.Enabled
				m.mu.RUnlock()

				if enabled {
					syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
					if err := m.Refresh(syncCtx); err != nil {
						m.log.Warn("Periyodik hava durumu güncelleme hatası", "err", err)
					}
					cancel()
				}
			}
		}
	}()

	m.log.Info("Hava durumu arka plan servisi başlatıldı",
		"sync_interval_min", cfg.SyncIntervalMin,
		"unit", cfg.Unit,
		"wind_unit", cfg.WindUnit)
}

// Close stops background goroutines cleanly.
func (m *DefaultWeatherManager) Close() error {
	select {
	case <-m.stopChan:
	default:
		close(m.stopChan)
	}
	return nil
}

// ReloadConfig re-reads config.json, updates ticker interval, and triggers refresh if units changed.
func (m *DefaultWeatherManager) ReloadConfig() error {
	newCfg := m.storage.LoadConfig()

	m.mu.Lock()
	oldCfg := m.config
	m.config = newCfg
	unitChanged := oldCfg.Unit != newCfg.Unit || oldCfg.WindUnit != newCfg.WindUnit
	m.mu.Unlock()

	select {
	case m.reloadChan <- struct{}{}:
	default:
	}

	m.log.Info("Hava durumu konfigürasyonu yenilendi",
		"interval_min", newCfg.SyncIntervalMin,
		"unit", newCfg.Unit,
		"wind_unit", newCfg.WindUnit,
		"enabled", newCfg.Enabled)

	if unitChanged && newCfg.Enabled {
		go func() {
			syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
			defer cancel()
			_ = m.Refresh(syncCtx)
		}()
	}

	return nil
}

// DetectLocation determines the user's location via IP geolocation, falling back to İzmir on error.
func (m *DefaultWeatherManager) DetectLocation(ctx context.Context) error {
	m.log.Info("IP tabanlı konum tespiti başlatılıyor...")

	city, err := m.fetchIPLocation(ctx)
	if err != nil {
		m.log.Warn("IP konum tespiti başarısız, İzmir varsayılan konumuna geçiliyor", "err", err)
		city = FallbackIzmirCity()
	} else {
		m.log.Info("IP konumu tespit edildi", "city", city.Name, "country", city.Country, "lat", city.Latitude, "lon", city.Longitude)
	}

	return m.SetActiveCity(ctx, city)
}

// SetActiveCity saves (if not already present) and activates the given city, then fetches fresh weather data.
func (m *DefaultWeatherManager) SetActiveCity(ctx context.Context, city WeatherCity) error {
	city = normalizeCity(city)

	m.mu.Lock()
	m.upsertCityLocked(city)
	m.state.ActiveCity = city
	m.state.Error = ""
	snapshot := cloneWeatherState(m.state)
	m.mu.Unlock()

	_ = m.storage.SaveState(snapshot)
	m.broadcast()

	return m.Refresh(ctx)
}

// SetActiveCityByID switches to an already-saved city by ID and refreshes forecast data.
func (m *DefaultWeatherManager) SetActiveCityByID(ctx context.Context, id string) error {
	m.mu.Lock()
	var found *WeatherCity
	for i := range m.state.SavedCities {
		if m.state.SavedCities[i].ID == id {
			c := m.state.SavedCities[i]
			found = &c
			break
		}
	}
	if found == nil {
		m.mu.Unlock()
		return fmt.Errorf("kayıtlı şehir bulunamadı: %s", id)
	}
	m.state.ActiveCity = *found
	m.state.Error = ""
	snapshot := cloneWeatherState(m.state)
	m.mu.Unlock()

	_ = m.storage.SaveState(snapshot)
	m.broadcast()

	return m.Refresh(ctx)
}

// AddCity adds a city to SavedCities and optionally activates + refreshes it.
func (m *DefaultWeatherManager) AddCity(ctx context.Context, city WeatherCity, activate bool) error {
	city = normalizeCity(city)

	m.mu.Lock()
	m.upsertCityLocked(city)
	if activate {
		m.state.ActiveCity = city
	}
	snapshot := cloneWeatherState(m.state)
	m.mu.Unlock()

	_ = m.storage.SaveState(snapshot)
	m.broadcast()

	if activate {
		return m.Refresh(ctx)
	}
	return nil
}

// RemoveCity deletes a saved city while guaranteeing at least one city remains.
func (m *DefaultWeatherManager) RemoveCity(ctx context.Context, id string) error {
	m.mu.Lock()
	if len(m.state.SavedCities) <= 1 {
		m.mu.Unlock()
		return fmt.Errorf("en az bir kayıtlı şehir bulunmalıdır")
	}

	nextCities := make([]WeatherCity, 0, len(m.state.SavedCities))
	for _, c := range m.state.SavedCities {
		if c.ID != id {
			nextCities = append(nextCities, c)
		}
	}
	if len(nextCities) == 0 {
		nextCities = []WeatherCity{FallbackIzmirCity()}
	}

	m.state.SavedCities = nextCities
	activeRemoved := m.state.ActiveCity.ID == id
	if activeRemoved {
		m.state.ActiveCity = nextCities[0]
	}
	snapshot := cloneWeatherState(m.state)
	m.mu.Unlock()

	_ = m.storage.SaveState(snapshot)
	m.broadcast()

	if activeRemoved {
		return m.Refresh(ctx)
	}
	return nil
}

func normalizeCity(c WeatherCity) WeatherCity {
	c.Name = strings.TrimSpace(c.Name)
	c.Admin1 = strings.TrimSpace(c.Admin1)
	c.Country = strings.TrimSpace(c.Country)
	if c.Name == "" {
		return FallbackIzmirCity()
	}
	if c.ID == "" {
		c.ID = CanonicalCityID(c.Latitude, c.Longitude)
	}
	return c
}

func (m *DefaultWeatherManager) upsertCityLocked(city WeatherCity) {
	for i, existing := range m.state.SavedCities {
		if existing.ID == city.ID || (strings.EqualFold(existing.Name, city.Name) && strings.EqualFold(existing.Country, city.Country)) {
			m.state.SavedCities[i] = city
			return
		}
	}
	m.state.SavedCities = append(m.state.SavedCities, city)
}

// Refresh fetches current, hourly, 7-day forecast, and air quality from Open-Meteo for the active city.
func (m *DefaultWeatherManager) Refresh(ctx context.Context) error {
	m.mu.Lock()
	city := m.state.ActiveCity
	cfg := m.config
	m.state.Syncing = true
	m.state.Error = ""
	m.mu.Unlock()

	m.broadcast()

	var (
		current  CurrentWeather
		hourly   []HourlyForecast
		daily    []DailyForecast
		tz       string
		fcErr    error
		aq       AirQuality
		aqErr    error
		wg       sync.WaitGroup
	)

	wg.Add(2)
	go func() {
		defer wg.Done()
		current, hourly, daily, tz, fcErr = m.fetchOpenMeteoForecast(ctx, city, cfg)
	}()
	go func() {
		defer wg.Done()
		aq, aqErr = m.fetchOpenMeteoAirQuality(ctx, city)
	}()
	wg.Wait()

	if fcErr != nil {
		m.mu.Lock()
		m.state.Syncing = false
		m.state.Error = "Hava durumu güncellenemedi"
		m.mu.Unlock()
		m.broadcast()
		return fcErr
	}
	if aqErr != nil {
		m.log.Warn("Hava kalitesi (AQI) verisi alınamadı", "err", aqErr)
	}

	now := time.Now()
	m.mu.Lock()
	if tz != "" && m.state.ActiveCity.ID == city.ID {
		m.state.ActiveCity.Timezone = tz
		for i := range m.state.SavedCities {
			if m.state.SavedCities[i].ID == city.ID {
				m.state.SavedCities[i].Timezone = tz
			}
		}
	}
	m.state.Timestamp = now.Unix()
	m.state.LastUpdated = now.Format("15:04")
	m.state.Unit = cfg.Unit
	m.state.WindUnit = cfg.WindUnit
	m.state.Syncing = false
	m.state.HasData = true
	m.state.Error = ""
	m.state.Current = current
	if aqErr == nil && aq.Available {
		m.state.AirQuality = aq
	}
	m.state.Hourly = hourly
	m.state.Daily = daily
	snapshot := cloneWeatherState(m.state)
	alertsEnabled := m.config.AlertsEnabled
	alertCb := m.alertCb
	m.mu.Unlock()

	if saveErr := m.storage.SaveState(snapshot); saveErr != nil {
		m.log.Error("Hava durumu önbelleği diske kaydedilemedi", "err", saveErr)
	}

	m.broadcast()
	m.log.Info("Hava durumu güncellendi",
		"city", city.Name,
		"temp", current.Temperature,
		"condition", current.Condition,
		"aqi", snapshot.AirQuality.EuropeanAQI)

	// Smart incoming rain/snow/storm alert with 3-hour anti-spam cooldown
	if alertsEnabled && alertCb != nil {
		if alert := EvaluateWeatherAlert(city, current, hourly); alert != nil {
			alertKey := city.ID + ":" + alert.Kind
			m.mu.Lock()
			shouldEmit := m.lastAlertKey != alertKey || time.Since(m.lastAlertTime) >= 3*time.Hour
			if shouldEmit {
				m.lastAlertKey = alertKey
				m.lastAlertTime = now
			}
			m.mu.Unlock()

			if shouldEmit {
				m.log.Info("Akıllı hava durumu uyarısı gönderiliyor", "kind", alert.Kind, "city", city.Name)
				alertCb(*alert)
			}
		}
	}

	return nil
}

// =========================================================================
// Open-Meteo Forecast API
// =========================================================================

type openMeteoForecastResp struct {
	Timezone string `json:"timezone"`
	Current  struct {
		Time                string  `json:"time"`
		Temperature2m       float64 `json:"temperature_2m"`
		RelativeHumidity2m  int     `json:"relative_humidity_2m"`
		ApparentTemperature float64 `json:"apparent_temperature"`
		IsDay               int     `json:"is_day"`
		Precipitation       float64 `json:"precipitation"`
		WeatherCode         int     `json:"weather_code"`
		SurfacePressure     float64 `json:"surface_pressure"`
		WindSpeed10m        float64 `json:"wind_speed_10m"`
		WindDirection10m    int     `json:"wind_direction_10m"`
	} `json:"current"`
	Hourly struct {
		Time                     []string  `json:"time"`
		Temperature2m            []float64 `json:"temperature_2m"`
		PrecipitationProbability []int     `json:"precipitation_probability"`
		WeatherCode              []int     `json:"weather_code"`
		IsDay                    []int     `json:"is_day"`
	} `json:"hourly"`
	Daily struct {
		Time                        []string  `json:"time"`
		WeatherCode                 []int     `json:"weather_code"`
		Temperature2mMax            []float64 `json:"temperature_2m_max"`
		Temperature2mMin            []float64 `json:"temperature_2m_min"`
		Sunrise                     []string  `json:"sunrise"`
		Sunset                      []string  `json:"sunset"`
		UVIndexMax                  []float64 `json:"uv_index_max"`
		PrecipitationProbabilityMax []int     `json:"precipitation_probability_max"`
	} `json:"daily"`
}

func (m *DefaultWeatherManager) fetchOpenMeteoForecast(
	ctx context.Context,
	city WeatherCity,
	cfg WeatherConfig,
) (CurrentWeather, []HourlyForecast, []DailyForecast, string, error) {
	tempUnit := "celsius"
	if cfg.Unit == "fahrenheit" {
		tempUnit = "fahrenheit"
	}
	windUnit := "kmh"
	if cfg.WindUnit == "ms" {
		windUnit = "ms"
	}

	endpoint := fmt.Sprintf(
		"https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f"+
			"&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m"+
			"&hourly=temperature_2m,precipitation_probability,weather_code,is_day"+
			"&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max"+
			"&timezone=auto&forecast_days=7&temperature_unit=%s&wind_speed_unit=%s",
		city.Latitude, city.Longitude, tempUnit, windUnit,
	)

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return CurrentWeather{}, nil, nil, "", err
	}
	req.Header.Set("User-Agent", "OgsShell/1.0 (Linux x86_64)")

	resp, err := m.httpClient.Do(req)
	if err != nil {
		return CurrentWeather{}, nil, nil, "", err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return CurrentWeather{}, nil, nil, "", fmt.Errorf("open-meteo status %d", resp.StatusCode)
	}

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return CurrentWeather{}, nil, nil, "", err
	}

	return parseOpenMeteoResponse(body)
}

func parseOpenMeteoResponse(body []byte) (CurrentWeather, []HourlyForecast, []DailyForecast, string, error) {
	var raw openMeteoForecastResp
	if err := json.Unmarshal(body, &raw); err != nil {
		return CurrentWeather{}, nil, nil, "", err
	}

	isDay := raw.Current.IsDay == 1
	cond, icon, cat := MapWMOCode(raw.Current.WeatherCode, isDay)

	current := CurrentWeather{
		Temperature:         round1(raw.Current.Temperature2m),
		ApparentTemperature: round1(raw.Current.ApparentTemperature),
		Humidity:            raw.Current.RelativeHumidity2m,
		WindSpeed:           round1(raw.Current.WindSpeed10m),
		WindDirection:       raw.Current.WindDirection10m,
		WindDirLabel:        WindDirectionLabel(raw.Current.WindDirection10m),
		Pressure:            round1(raw.Current.SurfacePressure),
		Precipitation:       round1(raw.Current.Precipitation),
		WeatherCode:         raw.Current.WeatherCode,
		Condition:           cond,
		Icon:                icon,
		Category:            cat,
		IsDay:               isDay,
	}

	// Build 7-day daily forecast
	daily := make([]DailyForecast, 0, len(raw.Daily.Time))
	for i, dStr := range raw.Daily.Time {
		wCode := safeInt(raw.Daily.WeatherCode, i)
		dCond, dIcon, _ := MapWMOCode(wCode, true)
		item := DailyForecast{
			Date:        dStr,
			DayLabel:    TurkishDayLabel(dStr, i),
			WeatherCode: wCode,
			Condition:   dCond,
			Icon:        dIcon,
			TempMax:     round1(safeFloat(raw.Daily.Temperature2mMax, i)),
			TempMin:     round1(safeFloat(raw.Daily.Temperature2mMin, i)),
			PrecipProb:  safeInt(raw.Daily.PrecipitationProbabilityMax, i),
			UVIndexMax:  round1(safeFloat(raw.Daily.UVIndexMax, i)),
			Sunrise:     ExtractHHMM(safeStr(raw.Daily.Sunrise, i)),
			Sunset:      ExtractHHMM(safeStr(raw.Daily.Sunset, i)),
		}
		daily = append(daily, item)
	}

	if len(daily) > 0 {
		current.TempMax = daily[0].TempMax
		current.TempMin = daily[0].TempMin
		current.UVIndex = daily[0].UVIndexMax
		current.Sunrise = daily[0].Sunrise
		current.Sunset = daily[0].Sunset
	}

	// Find starting hour index matching raw.Current.Time ("YYYY-MM-DDTHH:...")
	startIdx := 0
	if len(raw.Current.Time) >= 13 {
		curHourPrefix := raw.Current.Time[:13] // "YYYY-MM-DDTHH"
		for i, tStr := range raw.Hourly.Time {
			if len(tStr) >= 13 && tStr[:13] >= curHourPrefix {
				startIdx = i
				break
			}
		}
	}

	// Collect next 24 hours
	hourly := make([]HourlyForecast, 0, 24)
	for i := startIdx; i < len(raw.Hourly.Time) && len(hourly) < 24; i++ {
		hCode := safeInt(raw.Hourly.WeatherCode, i)
		hIsDay := safeInt(raw.Hourly.IsDay, i) == 1
		_, hIcon, _ := MapWMOCode(hCode, hIsDay)
		hProb := safeInt(raw.Hourly.PrecipitationProbability, i)

		if len(hourly) == 0 {
			current.PrecipProb = hProb
		}

		hourly = append(hourly, HourlyForecast{
			Time:        ExtractHHMM(raw.Hourly.Time[i]),
			FullTime:    raw.Hourly.Time[i],
			Temperature: round1(safeFloat(raw.Hourly.Temperature2m, i)),
			WeatherCode: hCode,
			Icon:        hIcon,
			PrecipProb:  hProb,
			IsDay:       hIsDay,
		})
	}

	return current, hourly, daily, raw.Timezone, nil
}

// =========================================================================
// Open-Meteo Air Quality API (European AQI, PM2.5, PM10, Ozone)
// =========================================================================

type openMeteoAirQualityResp struct {
	Current struct {
		EuropeanAQI float64 `json:"european_aqi"`
		PM10        float64 `json:"pm10"`
		PM25        float64 `json:"pm2_5"`
		Ozone       float64 `json:"ozone"`
	} `json:"current"`
}

func (m *DefaultWeatherManager) fetchOpenMeteoAirQuality(ctx context.Context, city WeatherCity) (AirQuality, error) {
	endpoint := fmt.Sprintf(
		"https://air-quality-api.open-meteo.com/v1/air-quality?latitude=%.4f&longitude=%.4f&current=european_aqi,pm10,pm2_5,ozone&timezone=auto",
		city.Latitude, city.Longitude,
	)

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return AirQuality{}, err
	}
	req.Header.Set("User-Agent", "OgsShell/1.0 (Linux x86_64)")

	resp, err := m.httpClient.Do(req)
	if err != nil {
		return AirQuality{}, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return AirQuality{}, fmt.Errorf("air-quality status %d", resp.StatusCode)
	}

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return AirQuality{}, err
	}

	return parseOpenMeteoAirQualityResponse(body)
}

func parseOpenMeteoAirQualityResponse(body []byte) (AirQuality, error) {
	var raw openMeteoAirQualityResp
	if err := json.Unmarshal(body, &raw); err != nil {
		return AirQuality{}, err
	}
	aqiVal := int(math.Round(raw.Current.EuropeanAQI))
	lvl, cat := MapEuropeanAQI(aqiVal)
	return AirQuality{
		Available:   true,
		EuropeanAQI: aqiVal,
		PM25:        round1(raw.Current.PM25),
		PM10:        round1(raw.Current.PM10),
		Ozone:       round1(raw.Current.Ozone),
		Level:       lvl,
		Category:    cat,
	}, nil
}

// =========================================================================
// Open-Meteo Geocoding API (City Search)
// =========================================================================

type openMeteoGeoResp struct {
	Results []struct {
		Name      string  `json:"name"`
		Admin1    string  `json:"admin1"`
		Country   string  `json:"country"`
		Latitude  float64 `json:"latitude"`
		Longitude float64 `json:"longitude"`
		Timezone  string  `json:"timezone"`
	} `json:"results"`
}

// SearchCities queries Open-Meteo Geocoding API with Turkish localization.
func (m *DefaultWeatherManager) SearchCities(ctx context.Context, query string) ([]WeatherCity, error) {
	q := strings.TrimSpace(query)
	if len(q) < 2 {
		return []WeatherCity{}, nil
	}

	endpoint := fmt.Sprintf(
		"https://geocoding-api.open-meteo.com/v1/search?name=%s&count=8&language=tr&format=json",
		url.QueryEscape(q),
	)

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", "OgsShell/1.0 (Linux x86_64)")

	resp, err := m.httpClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("geocoding status %d", resp.StatusCode)
	}

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, err
	}

	var raw openMeteoGeoResp
	if err := json.Unmarshal(body, &raw); err != nil {
		return nil, err
	}

	seen := make(map[string]bool)
	results := make([]WeatherCity, 0, len(raw.Results))
	for _, r := range raw.Results {
		id := CanonicalCityID(r.Latitude, r.Longitude)
		if seen[id] {
			continue
		}
		seen[id] = true
		results = append(results, WeatherCity{
			ID:        id,
			Name:      r.Name,
			Admin1:    r.Admin1,
			Country:   r.Country,
			Latitude:  r.Latitude,
			Longitude: r.Longitude,
			Timezone:  r.Timezone,
			IsAuto:    false,
		})
	}

	return results, nil
}

// =========================================================================
// IP-Based Geolocation (Primary: ipwho.is, Fallback: ip-api.com)
// =========================================================================

type ipWhoIsResp struct {
	Success   bool    `json:"success"`
	City      string  `json:"city"`
	Region    string  `json:"region"`
	Country   string  `json:"country"`
	Latitude  float64 `json:"latitude"`
	Longitude float64 `json:"longitude"`
	Timezone  struct {
		ID string `json:"id"`
	} `json:"timezone"`
}

type ipApiResp struct {
	Status     string  `json:"status"`
	City       string  `json:"city"`
	RegionName string  `json:"regionName"`
	Country    string  `json:"country"`
	Lat        float64 `json:"lat"`
	Lon        float64 `json:"lon"`
	Timezone   string  `json:"timezone"`
}

func (m *DefaultWeatherManager) fetchIPLocation(ctx context.Context) (WeatherCity, error) {
	geoCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	// 1. Primary: https://ipwho.is/
	if city, err := m.fetchFromIpWhoIs(geoCtx); err == nil {
		return city, nil
	}

	// 2. Fallback: http://ip-api.com/json/
	if city, err := m.fetchFromIpApi(geoCtx); err == nil {
		return city, nil
	}

	return WeatherCity{}, fmt.Errorf("tüm IP konum servisleri başarısız oldu")
}

func (m *DefaultWeatherManager) fetchFromIpWhoIs(ctx context.Context) (WeatherCity, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "https://ipwho.is/", nil)
	if err != nil {
		return WeatherCity{}, err
	}
	req.Header.Set("User-Agent", "OgsShell/1.0 (Linux x86_64)")

	resp, err := m.httpClient.Do(req)
	if err != nil {
		return WeatherCity{}, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return WeatherCity{}, fmt.Errorf("ipwho.is status %d", resp.StatusCode)
	}

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return WeatherCity{}, err
	}

	var parsed ipWhoIsResp
	if err := json.Unmarshal(body, &parsed); err != nil {
		return WeatherCity{}, err
	}
	if !parsed.Success || strings.TrimSpace(parsed.City) == "" {
		return WeatherCity{}, fmt.Errorf("ipwho.is returned unsuccessful response")
	}

	return WeatherCity{
		ID:        CanonicalCityID(parsed.Latitude, parsed.Longitude),
		Name:      parsed.City,
		Admin1:    parsed.Region,
		Country:   parsed.Country,
		Latitude:  parsed.Latitude,
		Longitude: parsed.Longitude,
		Timezone:  parsed.Timezone.ID,
		IsAuto:    true,
	}, nil
}

func (m *DefaultWeatherManager) fetchFromIpApi(ctx context.Context) (WeatherCity, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "http://ip-api.com/json/?fields=status,city,regionName,country,lat,lon,timezone", nil)
	if err != nil {
		return WeatherCity{}, err
	}
	req.Header.Set("User-Agent", "OgsShell/1.0 (Linux x86_64)")

	resp, err := m.httpClient.Do(req)
	if err != nil {
		return WeatherCity{}, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return WeatherCity{}, fmt.Errorf("ip-api status %d", resp.StatusCode)
	}

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return WeatherCity{}, err
	}

	var parsed ipApiResp
	if err := json.Unmarshal(body, &parsed); err != nil {
		return WeatherCity{}, err
	}
	if parsed.Status != "success" || strings.TrimSpace(parsed.City) == "" {
		return WeatherCity{}, fmt.Errorf("ip-api returned status %s", parsed.Status)
	}

	return WeatherCity{
		ID:        CanonicalCityID(parsed.Lat, parsed.Lon),
		Name:      parsed.City,
		Admin1:    parsed.RegionName,
		Country:   parsed.Country,
		Latitude:  parsed.Lat,
		Longitude: parsed.Lon,
		Timezone:  parsed.Timezone,
		IsAuto:    true,
	}, nil
}

func round1(v float64) float64 {
	return math.Round(v*10) / 10
}

func safeFloat(arr []float64, idx int) float64 {
	if idx >= 0 && idx < len(arr) {
		return arr[idx]
	}
	return 0
}

func safeInt(arr []int, idx int) int {
	if idx >= 0 && idx < len(arr) {
		return arr[idx]
	}
	return 0
}

func safeStr(arr []string, idx int) string {
	if idx >= 0 && idx < len(arr) {
		return arr[idx]
	}
	return ""
}
