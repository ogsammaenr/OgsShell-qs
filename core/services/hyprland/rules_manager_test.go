package hyprland

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestWindowRules_SeedAndLuaSynthesis(t *testing.T) {
	tmpDir := t.TempDir()
	mgr := NewManager(tmpDir)
	mgr.SetHyprctlRunner(func(args ...string) (string, error) {
		return "ok", nil
	})

	state, err := mgr.GetWindowRulesState()
	if err != nil {
		t.Fatalf("GetWindowRulesState hata verdi: %v", err)
	}
	if len(state.Rules) != 2 {
		t.Fatalf("2 varsayılan kural bekleniyordu, gelen: %d", len(state.Rules))
	}
	if len(state.Templates) < 5 {
		t.Fatalf("en az 5 hazır şablon bekleniyordu, gelen: %d", len(state.Templates))
	}

	luaBytes, err := os.ReadFile(filepath.Join(tmpDir, "lua", "generated_window_rules.lua"))
	if err != nil {
		t.Fatalf("generated_window_rules.lua okunamadı: %v", err)
	}
	luaStr := string(luaBytes)
	if !strings.Contains(luaStr, `_G.__ogsshell_window_rules = {}`) {
		t.Errorf("global registry eksik:\n%s", luaStr)
	}
	if !strings.Contains(luaStr, `class = "^(org\\.kde\\.umbrello)$"`) {
		t.Errorf("escaped regex bekleniyordu:\n%s", luaStr)
	}
	if !strings.Contains(luaStr, `size = { 880, 580 }`) {
		t.Errorf("integer size tablosu bekleniyordu:\n%s", luaStr)
	}
}

func TestWindowRules_ValidationRejectsBrokenInputs(t *testing.T) {
	tmpDir := t.TempDir()
	mgr := NewManager(tmpDir)
	mgr.SetHyprctlRunner(func(args ...string) (string, error) { return "ok", nil })

	// 1. Empty name
	if _, err := mgr.SaveWindowRule(WindowRule{
		Match: WindowRuleMatch{Class: "kitty"},
	}, false); err == nil {
		t.Errorf("boş kural adı reddedilmeliydi")
	}

	// 2. Empty match
	if _, err := mgr.SaveWindowRule(WindowRule{
		Name: "Boş Eşleşme",
	}, false); err == nil {
		t.Errorf("boş match reddedilmeliydi")
	}

	// 3. Invalid regex
	if _, err := mgr.SaveWindowRule(WindowRule{
		Name:  "Bozuk Regex",
		Match: WindowRuleMatch{Class: "^(unclosed"},
	}, false); err == nil {
		t.Errorf("bozuk regex reddedilmeliydi")
	}

	// 4. Float + Tile conflict
	if _, err := mgr.SaveWindowRule(WindowRule{
		Name:    "Çakışma",
		Match:   WindowRuleMatch{Class: "kitty"},
		Effects: WindowRuleEffects{Float: true, Tile: true},
	}, false); err == nil {
		t.Errorf("float+tile çakışması reddedilmeliydi")
	}

	// 5. Invalid raw_effects identifier
	if _, err := mgr.SaveWindowRule(WindowRule{
		Name:  "Kötü Ham Anahtar",
		Match: WindowRuleMatch{Class: "kitty"},
		Effects: WindowRuleEffects{
			RawEffects: map[string]string{"bad key!": "true"},
		},
	}, false); err == nil {
		t.Errorf("geçersiz raw_effects anahtarı reddedilmeliydi")
	}
}

func TestWindowRules_AutoVsManualApplyAndToggleEval(t *testing.T) {
	tmpDir := t.TempDir()
	mgr := NewManager(tmpDir)

	var calls [][]string
	evalShouldFail := false
	mgr.SetHyprctlRunner(func(args ...string) (string, error) {
		copied := append([]string(nil), args...)
		calls = append(calls, copied)
		if len(args) > 0 && args[0] == "eval" && evalShouldFail {
			return "error: rule_handle_missing", fmt.Errorf("exit 1")
		}
		return "ok", nil
	})

	// Manual mode save should NOT call hyprctl and should set PendingApply=true
	st, err := mgr.SaveWindowRule(WindowRule{
		ID:      "wr_pip",
		Name:    "PiP",
		Enabled: true,
		Match:   WindowRuleMatch{Title: "^Picture-in-Picture$"},
		Effects: WindowRuleEffects{
			Float:           true,
			Pin:             true,
			KeepAspectRatio: true,
			Size:            WindowRuleSize{Enabled: true, Width: "60%", Height: "40%"},
			Move:            WindowRuleMove{Enabled: true, X: "monitor_w-496", Y: "monitor_h-286"},
			Opacity:         WindowRuleOpacity{Enabled: true, Active: 0.95, Inactive: 0.85},
			RawEffects:      map[string]string{"render_unfocused": "true", "content": "video"},
		},
	}, false)
	if err != nil {
		t.Fatalf("SaveWindowRule (manual) başarısız: %v", err)
	}
	if !st.PendingApply {
		t.Errorf("manual kayıtta PendingApply=true olmalıydı")
	}
	if len(calls) != 0 {
		t.Errorf("manual kayıtta hyprctl çağrılmamalıydı, çağrılar: %v", calls)
	}
	if !strings.Contains(st.GeneratedLua, `size = "60% 40%"`) {
		t.Errorf("yüzde tabanlı size string olmalıydı:\n%s", st.GeneratedLua)
	}
	if !strings.Contains(st.GeneratedLua, `opacity = "0.95 0.85"`) {
		t.Errorf("opacity string bekleniyordu:\n%s", st.GeneratedLua)
	}
	if !strings.Contains(st.GeneratedLua, `render_unfocused = true`) || !strings.Contains(st.GeneratedLua, `content = "video"`) {
		t.Errorf("raw_effects doğru tip ile sentezlenmeliydi:\n%s", st.GeneratedLua)
	}

	// Explicit ApplyWindowRules triggers hyprctl reload and clears PendingApply
	st, err = mgr.ApplyWindowRules()
	if err != nil {
		t.Fatalf("ApplyWindowRules başarısız: %v", err)
	}
	if st.PendingApply {
		t.Errorf("ApplyWindowRules sonrası PendingApply=false olmalıydı")
	}
	if len(calls) != 1 || calls[0][0] != "reload" {
		t.Errorf("reload bekleniyordu, gelen: %v", calls)
	}

	// Auto-apply Toggle uses 0ms eval when handle exists
	calls = nil
	st, err = mgr.ToggleWindowRule("wr_pip", false, true)
	if err != nil {
		t.Fatalf("ToggleWindowRule başarısız: %v", err)
	}
	if len(calls) != 1 || calls[0][0] != "eval" || !strings.Contains(calls[0][1], `:set_enabled(false)`) {
		t.Errorf("0ms eval bekleniyordu, gelen: %v", calls)
	}

	// Auto-apply Toggle falls back to reload if eval handle is missing
	calls = nil
	evalShouldFail = true
	_, err = mgr.ToggleWindowRule("wr_pip", true, true)
	if err != nil {
		t.Fatalf("ToggleWindowRule fallback başarısız: %v", err)
	}
	if len(calls) != 2 || calls[0][0] != "eval" || calls[1][0] != "reload" {
		t.Errorf("eval + reload fallback bekleniyordu, gelen: %v", calls)
	}
}

func TestWindowRules_ReorderDuplicateDeleteAndActiveWindows(t *testing.T) {
	tmpDir := t.TempDir()
	mgr := NewManager(tmpDir)
	mgr.SetHyprctlRunner(func(args ...string) (string, error) {
		if len(args) >= 2 && args[0] == "clients" && args[1] == "-j" {
			return `[
				{"address":"0x2","class":"zed","initialClass":"zed","title":"main.go","initialTitle":"Zed","workspace":{"id":2,"name":"2"},"monitor":0,"at":[0,0],"size":[1200,800],"floating":false,"fullscreen":0,"pinned":false,"xwayland":false,"hidden":false,"visible":true,"focusHistoryID":1,"pid":200,"mapped":true},
				{"address":"0x1","class":"firefox","initialClass":"firefox","title":"Docs","initialTitle":"Firefox","workspace":{"id":1,"name":"1"},"monitor":0,"at":[10,20],"size":[1400,900],"floating":true,"fullscreen":0,"pinned":false,"xwayland":false,"hidden":false,"visible":true,"focusHistoryID":0,"pid":100,"mapped":true}
			]`, nil
		}
		return "ok", nil
	})

	// Duplicate first rule
	st, err := mgr.DuplicateWindowRule("wr_umbrello", false)
	if err != nil {
		t.Fatalf("DuplicateWindowRule başarısız: %v", err)
	}
	if len(st.Rules) != 3 {
		t.Fatalf("3 kural bekleniyordu, gelen: %d", len(st.Rules))
	}
	dupID := st.Rules[1].ID

	// Reorder: put wr_ogsshell_settings first
	st, err = mgr.ReorderWindowRules([]string{"wr_ogsshell_settings", dupID, "wr_umbrello"}, false)
	if err != nil {
		t.Fatalf("ReorderWindowRules başarısız: %v", err)
	}
	if st.Rules[0].ID != "wr_ogsshell_settings" || st.Rules[2].ID != "wr_umbrello" {
		t.Errorf("sıralama hatalı: %+v", st.Rules)
	}

	// Delete duplicated rule
	st, err = mgr.DeleteWindowRule(dupID, false)
	if err != nil {
		t.Fatalf("DeleteWindowRule başarısız: %v", err)
	}
	if len(st.Rules) != 2 {
		t.Fatalf("silme sonrası 2 kural bekleniyordu, gelen: %d", len(st.Rules))
	}

	// Active windows sorted alphabetically by class
	wins, err := mgr.GetActiveWindows()
	if err != nil {
		t.Fatalf("GetActiveWindows başarısız: %v", err)
	}
	if len(wins) != 2 || wins[0].Class != "firefox" || wins[1].Class != "zed" {
		t.Errorf("açık pencereler hatalı: %+v", wins)
	}
}
