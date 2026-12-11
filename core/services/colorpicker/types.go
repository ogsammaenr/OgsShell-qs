package colorpicker

// ColorPickerConfig holds hyprpicker and history configuration loaded from config.json.
type ColorPickerConfig struct {
	DefaultFormat  string `json:"default_format"`  // "hex" | "rgb" | "hsl" | "oklch"
	LowercaseHex   bool   `json:"lowercase_hex"`   // true => #a7c080, false => #A7C080
	ZoomScale      int    `json:"zoom_scale"`      // 1..10 (hyprpicker -s)
	LensRadius     int    `json:"lens_radius"`     // 40..240 (hyprpicker -u)
	RenderInactive bool   `json:"render_inactive"` // hyprpicker -r
	MaxHistory     int    `json:"max_history"`     // 10..100 (default 30)
}

// DefaultConfig returns sensible defaults for the color picker service.
func DefaultConfig() ColorPickerConfig {
	return ColorPickerConfig{
		DefaultFormat:  "hex",
		LowercaseHex:   false,
		ZoomScale:      5,
		LensRadius:     100,
		RenderInactive: true,
		MaxHistory:     30,
	}
}

// ColorEntry represents a single picked or favorited color with precomputed formats.
type ColorEntry struct {
	ID        string `json:"id"`
	Hex       string `json:"hex"`
	RGB       string `json:"rgb"`
	HSL       string `json:"hsl"`
	OKLCH     string `json:"oklch"`
	R         uint8  `json:"r"`
	G         uint8  `json:"g"`
	B         uint8  `json:"b"`
	Timestamp int64  `json:"timestamp"`
	Favorite  bool   `json:"favorite"`
}

// ColorPickerState represents the full state broadcast via `color_history_update`.
type ColorPickerState struct {
	ActiveFormat string            `json:"active_format"`
	LowercaseHex bool              `json:"lowercase_hex"`
	IsPicking    bool              `json:"is_picking"`
	Config       ColorPickerConfig `json:"config"`
	History      []ColorEntry      `json:"history"`
	Favorites    []ColorEntry      `json:"favorites"`
}

// ColorPickedPayload is broadcast via `color_picked` after hyprpicker succeeds.
type ColorPickedPayload struct {
	Entry          ColorEntry `json:"entry"`
	Format         string     `json:"format"`
	CopiedValue    string     `json:"copied_value"`
	SecondaryValue string     `json:"secondary_value"`
}

// PersistedStore is the on-disk schema for $XDG_CONFIG_HOME/ogsShell/color_history.json.
type PersistedStore struct {
	ActiveFormat string       `json:"active_format"`
	History      []ColorEntry `json:"history"`
	Favorites    []ColorEntry `json:"favorites"`
}

// Action Request Payloads:

// PickColorPayload defines arguments for `pick_color`.
type PickColorPayload struct {
	Format string `json:"format,omitempty"` // optional one-shot override: hex|rgb|hsl|oklch
}

// CopyColorPayload defines arguments for `copy_color`.
type CopyColorPayload struct {
	Hex    string `json:"hex,omitempty"`
	Format string `json:"format,omitempty"`
	Value  string `json:"value,omitempty"` // direct raw value override (e.g. a generated shade)
}

// ToggleFavoritePayload defines arguments for `toggle_favorite_color`.
type ToggleFavoritePayload struct {
	Hex string `json:"hex"`
}

// DeleteColorPayload defines arguments for `delete_color_item`.
type DeleteColorPayload struct {
	Hex           string `json:"hex"`
	FromFavorites bool   `json:"from_favorites,omitempty"`
}

// SetFormatPayload defines arguments for `set_color_format`.
type SetFormatPayload struct {
	Format string `json:"format"`
}
