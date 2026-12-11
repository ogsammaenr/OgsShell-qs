package colorpicker

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestColorConversions(t *testing.T) {
	r, g, b, err := ParseHex("#a7c080")
	if err != nil {
		t.Fatalf("ParseHex failed: %v", err)
	}
	if r != 167 || g != 192 || b != 128 {
		t.Fatalf("unexpected rgb: %d,%d,%d", r, g, b)
	}

	if got := FormatHex(r, g, b, false); got != "#A7C080" {
		t.Fatalf("expected #A7C080, got %s", got)
	}
	if got := FormatHex(r, g, b, true); got != "#a7c080" {
		t.Fatalf("expected #a7c080, got %s", got)
	}
	if got := FormatRGB(r, g, b); got != "rgb(167, 192, 128)" {
		t.Fatalf("unexpected RGB: %s", got)
	}
	if got := FormatHSL(r, g, b); got != "hsl(83, 34%, 63%)" {
		t.Fatalf("unexpected HSL: %s", got)
	}

	oklch := FormatOKLCH(r, g, b)
	if !strings.HasPrefix(oklch, "oklch(0.77") {
		t.Fatalf("unexpected OKLCH for #A7C080: %s", oklch)
	}

	// Achromatic white & black
	if got := FormatOKLCH(255, 255, 255); got != "oklch(1.000 0.000 0.0)" {
		t.Fatalf("unexpected white OKLCH: %s", got)
	}
	if got := FormatOKLCH(0, 0, 0); got != "oklch(0.000 0.000 0.0)" {
		t.Fatalf("unexpected black OKLCH: %s", got)
	}
}

func TestManagerPickDeduplicateAndFavorites(t *testing.T) {
	tmp := t.TempDir()
	histPath := filepath.Join(tmp, "color_history.json")
	cfgPath := filepath.Join(tmp, "config.json")

	// Write custom config with max_history = 10
	cfgJSON := `{"color_picker":{"default_format":"hex","lowercase_hex":false,"zoom_scale":6,"lens_radius":120,"render_inactive":true,"max_history":10}}`
	if err := os.WriteFile(cfgPath, []byte(cfgJSON), 0644); err != nil {
		t.Fatalf("write config: %v", err)
	}

	var nextPick string
	var lastClip string
	mgr, err := NewColorPickerManagerWithDeps(
		NewStorageAtPaths(histPath, cfgPath),
		func(cfg ColorPickerConfig) (string, error) { return nextPick, nil },
		func(text string) error { lastClip = text; return nil },
	)
	if err != nil {
		t.Fatalf("new manager: %v", err)
	}

	// Pick first color
	nextPick = "#89b4fa"
	res, err := mgr.PickColor("")
	if err != nil || res == nil {
		t.Fatalf("pick 1 failed: %v", err)
	}
	if res.CopiedValue != "#89B4FA" || lastClip != "#89B4FA" {
		t.Fatalf("expected #89B4FA copied, got %s / %s", res.CopiedValue, lastClip)
	}

	// Pick second color with format override
	nextPick = "#a7c080"
	res2, err := mgr.PickColor("rgb")
	if err != nil || res2 == nil {
		t.Fatalf("pick 2 failed: %v", err)
	}
	if res2.CopiedValue != "rgb(167, 192, 128)" || lastClip != "rgb(167, 192, 128)" {
		t.Fatalf("expected rgb override, got %s", res2.CopiedValue)
	}

	// Re-pick first color: should deduplicate and move to front
	nextPick = "#89B4FA"
	if _, err := mgr.PickColor(""); err != nil {
		t.Fatalf("pick 3 failed: %v", err)
	}

	st := mgr.GetState()
	if len(st.History) != 2 {
		t.Fatalf("expected 2 deduplicated history items, got %d", len(st.History))
	}
	if st.History[0].Hex != "#89B4FA" {
		t.Fatalf("expected #89B4FA at top, got %s", st.History[0].Hex)
	}

	// Favorite toggle & clear history should preserve favorites
	st, err = mgr.ToggleFavorite("#89B4FA")
	if err != nil || len(st.Favorites) != 1 || !st.History[0].Favorite {
		t.Fatalf("favorite toggle failed: %+v, err=%v", st, err)
	}

	st, err = mgr.ClearHistory()
	if err != nil || len(st.History) != 0 || len(st.Favorites) != 1 {
		t.Fatalf("clear history should preserve favorites: hist=%d fav=%d", len(st.History), len(st.Favorites))
	}

	// Cancel returns nil, nil
	nextPick = ""
	canceled, err := mgr.PickColor("")
	if err != nil || canceled != nil {
		t.Fatalf("expected graceful cancel, got payload=%v err=%v", canceled, err)
	}

	// Reload config with lowercase_hex=true should reformat stored favorites
	cfgJSON2 := `{"color_picker":{"default_format":"oklch","lowercase_hex":true}}`
	if err := os.WriteFile(cfgPath, []byte(cfgJSON2), 0644); err != nil {
		t.Fatalf("write config 2: %v", err)
	}
	st = mgr.ReloadConfig()
	if st.ActiveFormat != "oklch" || !st.LowercaseHex || st.Favorites[0].Hex != "#89b4fa" {
		t.Fatalf("reload config mismatch: %+v", st)
	}
}
