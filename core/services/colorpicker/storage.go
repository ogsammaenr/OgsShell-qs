package colorpicker

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
)

// Storage handles atomic persistence for color_history.json and reading color_picker config.
type Storage struct {
	historyFilePath string
	configFilePath  string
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
		historyFilePath: filepath.Join(ogsDir, "color_history.json"),
		configFilePath:  filepath.Join(ogsDir, "config.json"),
	}
}

// NewStorageAtPaths creates a storage instance with custom paths (for unit tests).
func NewStorageAtPaths(historyPath, configPath string) *Storage {
	return &Storage{
		historyFilePath: historyPath,
		configFilePath:  configPath,
	}
}

type configRoot struct {
	ColorPicker *struct {
		DefaultFormat  string `json:"default_format,omitempty"`
		LowercaseHex   *bool  `json:"lowercase_hex,omitempty"`
		ZoomScale      *int   `json:"zoom_scale,omitempty"`
		LensRadius     *int   `json:"lens_radius,omitempty"`
		RenderInactive *bool  `json:"render_inactive,omitempty"`
		MaxHistory     *int   `json:"max_history,omitempty"`
	} `json:"color_picker,omitempty"`
}

func clampInt(v, lo, hi int) int {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}

// LoadConfig reads the "color_picker" section from $XDG_CONFIG_HOME/ogsShell/config.json.
func (s *Storage) LoadConfig() ColorPickerConfig {
	cfg := DefaultConfig()

	data, err := os.ReadFile(s.configFilePath)
	if err != nil {
		return cfg
	}

	var root configRoot
	if err := json.Unmarshal(data, &root); err != nil || root.ColorPicker == nil {
		return cfg
	}

	cp := root.ColorPicker
	if cp.DefaultFormat != "" {
		cfg.DefaultFormat = NormalizeFormat(cp.DefaultFormat)
	}
	if cp.LowercaseHex != nil {
		cfg.LowercaseHex = *cp.LowercaseHex
	}
	if cp.ZoomScale != nil {
		cfg.ZoomScale = clampInt(*cp.ZoomScale, 1, 10)
	}
	if cp.LensRadius != nil {
		cfg.LensRadius = clampInt(*cp.LensRadius, 40, 240)
	}
	if cp.RenderInactive != nil {
		cfg.RenderInactive = *cp.RenderInactive
	}
	if cp.MaxHistory != nil {
		cfg.MaxHistory = clampInt(*cp.MaxHistory, 10, 100)
	}

	return cfg
}

// LoadStore reads color_history.json from disk, normalizing entries against current config.
func (s *Storage) LoadStore(cfg ColorPickerConfig) (*PersistedStore, error) {
	store := &PersistedStore{
		ActiveFormat: cfg.DefaultFormat,
		History:      []ColorEntry{},
		Favorites:    []ColorEntry{},
	}

	data, err := os.ReadFile(s.historyFilePath)
	if err != nil {
		if os.IsNotExist(err) {
			return store, nil
		}
		return store, err
	}

	var loaded PersistedStore
	if err := json.Unmarshal(data, &loaded); err != nil {
		return store, err
	}

	if loaded.ActiveFormat != "" {
		store.ActiveFormat = NormalizeFormat(loaded.ActiveFormat)
	}

	favMap := make(map[string]bool)
	for _, f := range loaded.Favorites {
		r, g, b, err := ParseHex(f.Hex)
		if err != nil {
			continue
		}
		key := CanonicalHex(f.Hex)
		if favMap[key] {
			continue
		}
		favMap[key] = true
		entry := BuildColorEntry(r, g, b, cfg.LowercaseHex, true, f.Timestamp)
		if f.ID != "" {
			entry.ID = f.ID
		}
		store.Favorites = append(store.Favorites, entry)
	}

	seenHist := make(map[string]bool)
	for _, h := range loaded.History {
		r, g, b, err := ParseHex(h.Hex)
		if err != nil {
			continue
		}
		key := CanonicalHex(h.Hex)
		if seenHist[key] {
			continue
		}
		seenHist[key] = true
		entry := BuildColorEntry(r, g, b, cfg.LowercaseHex, favMap[key], h.Timestamp)
		if h.ID != "" {
			entry.ID = h.ID
		}
		store.History = append(store.History, entry)
		if len(store.History) >= cfg.MaxHistory {
			break
		}
	}

	return store, nil
}

// SaveStore atomically commits color_history.json to disk.
func (s *Storage) SaveStore(store *PersistedStore) error {
	if store == nil {
		return fmt.Errorf("cannot save nil color picker store")
	}

	if err := os.MkdirAll(filepath.Dir(s.historyFilePath), 0755); err != nil {
		return fmt.Errorf("failed to ensure color history dir: %w", err)
	}

	data, err := json.MarshalIndent(store, "", "  ")
	if err != nil {
		return fmt.Errorf("failed to marshal color history: %w", err)
	}

	tmpFile := s.historyFilePath + ".tmp"
	if err := os.WriteFile(tmpFile, data, 0644); err != nil {
		return fmt.Errorf("failed to write temp color history: %w", err)
	}

	if err := os.Rename(tmpFile, s.historyFilePath); err != nil {
		return fmt.Errorf("failed to rename temp color history: %w", err)
	}

	return nil
}
