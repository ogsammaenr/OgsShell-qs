package hyprland

// =========================================================================
// Hyprland 0.57.2 Window Rules — Single Source of Truth Data Model
// Persisted in ~/.config/ogsShell/window_rules.json
// Synthesized into ~/.config/hypr/lua/generated_window_rules.lua
// =========================================================================

// WindowRuleMatch represents the `match = { ... }` table of `hl.window_rule`.
// String fields are Hyprland regexes; pointer booleans are omitted when nil.
type WindowRuleMatch struct {
	Class        string `json:"class,omitempty"`
	Title        string `json:"title,omitempty"`
	InitialClass string `json:"initial_class,omitempty"`
	InitialTitle string `json:"initial_title,omitempty"`
	Workspace    string `json:"workspace,omitempty"`
	Tag          string `json:"tag,omitempty"`
	XWayland     *bool  `json:"xwayland,omitempty"`
	Float        *bool  `json:"float,omitempty"`
	Fullscreen   *bool  `json:"fullscreen,omitempty"`
	Pin          *bool  `json:"pin,omitempty"`
}

// WindowRuleSize controls window dimensions (supports px integers or Hyprland expressions like "60%").
type WindowRuleSize struct {
	Enabled bool   `json:"enabled"`
	Width   string `json:"width,omitempty"`
	Height  string `json:"height,omitempty"`
}

// WindowRuleMove controls window placement (supports px integers or expressions like "monitor_w-496").
type WindowRuleMove struct {
	Enabled bool   `json:"enabled"`
	X       string `json:"x,omitempty"`
	Y       string `json:"y,omitempty"`
}

// WindowRuleOpacity controls active and inactive window opacity.
type WindowRuleOpacity struct {
	Enabled  bool    `json:"enabled"`
	Active   float64 `json:"active"`
	Inactive float64 `json:"inactive"`
	Override bool    `json:"override,omitempty"`
}

// WindowRuleEffects contains structured core & advanced effects plus an escape hatch (`raw_effects`)
// for arbitrary Hyprland 0.57+ Lua rule fields.
type WindowRuleEffects struct {
	// Core Placement & Geometry
	Float     bool              `json:"float,omitempty"`
	Tile      bool              `json:"tile,omitempty"`
	Center    bool              `json:"center,omitempty"`
	Pin       bool              `json:"pin,omitempty"`
	Size      WindowRuleSize    `json:"size"`
	Move      WindowRuleMove    `json:"move"`
	Workspace string            `json:"workspace,omitempty"`

	// Core Appearance
	Opacity    WindowRuleOpacity `json:"opacity"`
	NoBlur     bool              `json:"no_blur,omitempty"`
	NoShadow   bool              `json:"no_shadow,omitempty"`
	BorderSize *int              `json:"border_size,omitempty"`
	Rounding   *int              `json:"rounding,omitempty"`

	// Advanced Behaviors
	NoAnim          bool              `json:"no_anim,omitempty"`
	Animation       string            `json:"animation,omitempty"`
	SuppressEvent   string            `json:"suppress_event,omitempty"`
	KeepAspectRatio bool              `json:"keep_aspect_ratio,omitempty"`
	StayFocused     bool              `json:"stay_focused,omitempty"`
	NoFocus         bool              `json:"no_focus,omitempty"`
	IdleInhibit     string            `json:"idle_inhibit,omitempty"` // "", "none", "always", "focus", "fullscreen"
	Fullscreen      bool              `json:"fullscreen,omitempty"`
	Maximize        bool              `json:"maximize,omitempty"`
	RawEffects      map[string]string `json:"raw_effects,omitempty"`
}

// WindowRule defines a single managed Hyprland window rule.
type WindowRule struct {
	ID          string            `json:"id"`
	Name        string            `json:"name"`
	Description string            `json:"description,omitempty"`
	Enabled     bool              `json:"enabled"`
	Match       WindowRuleMatch   `json:"match"`
	MatchModes  map[string]string `json:"match_modes,omitempty"` // e.g. {"class": "exact", "title": "contains"}
	Effects     WindowRuleEffects `json:"effects"`
	CreatedAt   int64             `json:"created_at,omitempty"`
	UpdatedAt   int64             `json:"updated_at,omitempty"`
}

// WindowRulesFile is the versioned disk schema for ~/.config/ogsShell/window_rules.json.
// Structured with `version` so future rule types (e.g. layer_rules) can be added cleanly.
type WindowRulesFile struct {
	Version int          `json:"version"`
	Rules   []WindowRule `json:"rules"`
}

// WindowRuleTemplate provides a curated starter rule for the Settings App template gallery.
type WindowRuleTemplate struct {
	ID          string     `json:"id"`
	Name        string     `json:"name"`
	Description string     `json:"description"`
	Icon        string     `json:"icon"`
	Rule        WindowRule `json:"rule"`
}

// WindowRulesState is broadcast via `window_rules_update` over IPC.
type WindowRulesState struct {
	Rules        []WindowRule         `json:"rules"`
	Templates    []WindowRuleTemplate `json:"templates"`
	PendingApply bool                 `json:"pending_apply"`
	GeneratedLua string               `json:"generated_lua"`
	ConfigPath   string               `json:"config_path"`
	LuaPath      string               `json:"lua_path"`
}

// ActiveWindowInfo represents a currently open Hyprland client from `hyprctl clients -j`.
type ActiveWindowInfo struct {
	Address        string `json:"address"`
	Class          string `json:"class"`
	InitialClass   string `json:"initial_class"`
	Title          string `json:"title"`
	InitialTitle   string `json:"initial_title"`
	WorkspaceID    int    `json:"workspace_id"`
	WorkspaceName  string `json:"workspace_name"`
	Monitor        int    `json:"monitor"`
	At             [2]int `json:"at"`
	Size           [2]int `json:"size"`
	Floating       bool   `json:"floating"`
	Fullscreen     bool   `json:"fullscreen"`
	Pinned         bool   `json:"pinned"`
	XWayland       bool   `json:"xwayland"`
	Hidden         bool   `json:"hidden"`
	Visible        bool   `json:"visible"`
	FocusHistoryID int    `json:"focus_history_id"`
	PID            int    `json:"pid"`
}

// =========================================================================
// Window Rules IPC Payloads
// =========================================================================

type SaveWindowRulePayload struct {
	Rule      WindowRule `json:"rule"`
	AutoApply *bool      `json:"auto_apply,omitempty"`
}

type DeleteWindowRulePayload struct {
	ID        string `json:"id"`
	AutoApply *bool  `json:"auto_apply,omitempty"`
}

type ToggleWindowRulePayload struct {
	ID        string `json:"id"`
	Enabled   bool   `json:"enabled"`
	AutoApply *bool  `json:"auto_apply,omitempty"`
}

type ReorderWindowRulesPayload struct {
	IDs       []string `json:"ids"`
	AutoApply *bool    `json:"auto_apply,omitempty"`
}

type DuplicateWindowRulePayload struct {
	ID        string `json:"id"`
	AutoApply *bool  `json:"auto_apply,omitempty"`
}

type WindowPickedPayload struct {
	Class        string `json:"class"`
	InitialClass string `json:"initial_class,omitempty"`
	Title        string `json:"title,omitempty"`
	Width        int    `json:"width,omitempty"`
	Height       int    `json:"height,omitempty"`
	Cancelled    bool   `json:"cancelled,omitempty"`
}

// =========================================================================
// Default Seed Rules & Built-In Templates
// =========================================================================

func intPtr(v int) *int { return &v }

// DefaultSeedWindowRules seeds the initial rules migrated from ~/.config/hypr/lua/core/rules.lua.
func DefaultSeedWindowRules() []WindowRule {
	return []WindowRule{
		{
			ID:          "wr_umbrello",
			Name:        "Umbrello UML",
			Description: "Umbrello pencerelerini yüzer (float) olarak aç",
			Enabled:     true,
			Match: WindowRuleMatch{
				Class: "^(org\\.kde\\.umbrello)$",
			},
			MatchModes: map[string]string{
				"class": "exact",
			},
			Effects: WindowRuleEffects{
				Float: true,
			},
		},
		{
			ID:          "wr_ogsshell_settings",
			Name:        "ogsShell Ayarlar",
			Description: "Ayarlar penceresini ortalanmış ve yüzer aç",
			Enabled:     true,
			Match: WindowRuleMatch{
				Title: "^(ogsShell Ayarlar)$",
			},
			MatchModes: map[string]string{
				"title": "exact",
			},
			Effects: WindowRuleEffects{
				Float:  true,
				Center: true,
				Size: WindowRuleSize{
					Enabled: true,
					Width:   "880",
					Height:  "580",
				},
			},
		},
	}
}

// BuiltInWindowRuleTemplates returns curated one-click templates for the Settings App.
func BuiltInWindowRuleTemplates() []WindowRuleTemplate {
	return []WindowRuleTemplate{
		{
			ID:          "tpl_pip",
			Name:        "Picture-in-Picture (PiP)",
			Description: "Tarayıcı PiP videolarını sağ alt köşeye sabitler ve en-boy oranını korur.",
			Icon:        "󰹙",
			Rule: WindowRule{
				Name:        "Picture-in-Picture",
				Description: "Yüzer, sabitlenmiş PiP video penceresi",
				Enabled:     true,
				Match: WindowRuleMatch{
					Title: "^(Picture-in-Picture|Resim içinde Resim)$",
				},
				MatchModes: map[string]string{"title": "regex"},
				Effects: WindowRuleEffects{
					Float:           true,
					Pin:             true,
					KeepAspectRatio: true,
					Size: WindowRuleSize{
						Enabled: true,
						Width:   "480",
						Height:  "270",
					},
					Move: WindowRuleMove{
						Enabled: true,
						X:       "monitor_w-496",
						Y:       "monitor_h-286",
					},
				},
			},
		},
		{
			ID:          "tpl_floating_dialog",
			Name:        "Yüzer Diyalog / Yardımcı",
			Description: "Seçilen uygulamayı ortalanmış yüzer pencere olarak açar.",
			Icon:        "󰖲",
			Rule: WindowRule{
				Name:        "Yüzer Uygulama",
				Description: "Ortalanmış yüzer pencere kuralı",
				Enabled:     true,
				Match: WindowRuleMatch{
					Class: "^(org\\.pulseaudio\\.pavucontrol)$",
				},
				MatchModes: map[string]string{"class": "exact"},
				Effects: WindowRuleEffects{
					Float:  true,
					Center: true,
					Size: WindowRuleSize{
						Enabled: true,
						Width:   "840",
						Height:  "560",
					},
				},
			},
		},
		{
			ID:          "tpl_transparent",
			Name:        "Şeffaf Pencere",
			Description: "Aktif ve pasif pencere opaklığını özelleştirir.",
			Icon:        "󰂵",
			Rule: WindowRule{
				Name:        "Şeffaf Pencere",
				Description: "Özel aktif/pasif şeffaflık",
				Enabled:     true,
				Match: WindowRuleMatch{
					Class: "^(kitty)$",
				},
				MatchModes: map[string]string{"class": "exact"},
				Effects: WindowRuleEffects{
					Opacity: WindowRuleOpacity{
						Enabled:  true,
						Active:   0.92,
						Inactive: 0.84,
					},
				},
			},
		},
		{
			ID:          "tpl_gaming",
			Name:        "Oyun / Performans Kuralı",
			Description: "Blur, gölge, animasyon ve kenarlığı kapatır; ekran uykusunu engeller.",
			Icon:        "󰊗",
			Rule: WindowRule{
				Name:        "Oyun Performansı",
				Description: "Düşük gecikmeli oyun penceresi",
				Enabled:     true,
				Match: WindowRuleMatch{
					Class: "^(steam_app_.*)$",
				},
				MatchModes: map[string]string{"class": "regex"},
				Effects: WindowRuleEffects{
					NoBlur:      true,
					NoShadow:    true,
					NoAnim:      true,
					BorderSize:  intPtr(0),
					Rounding:    intPtr(0),
					IdleInhibit: "fullscreen",
				},
			},
		},
		{
			ID:          "tpl_workspace",
			Name:        "Çalışma Alanına Sabitle",
			Description: "Uygulamayı otomatik olarak belirli bir workspace üzerinde açar.",
			Icon:        "󱂬",
			Rule: WindowRule{
				Name:        "Workspace Sabitleme",
				Description: "Uygulamayı belirli çalışma alanına gönderir",
				Enabled:     true,
				Match: WindowRuleMatch{
					Class: "^(vesktop|discord)$",
				},
				MatchModes: map[string]string{"class": "regex"},
				Effects: WindowRuleEffects{
					Workspace: "4 silent",
				},
			},
		},
	}
}
