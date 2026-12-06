package hyprland

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

var (
	luaIdentRegex = regexp.MustCompile(`^[a-zA-Z_][a-zA-Z0-9_]*$`)
	ruleIDSanitRe = regexp.MustCompile(`[^a-zA-Z0-9_-]`)
)

// SetOnWindowRulesChange registers a callback triggered when window rules state updates.
func (m *Manager) SetOnWindowRulesChange(cb WindowRulesChangeCallback) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.onWindowRulesChange = cb
}

// SetHyprctlRunner overrides the hyprctl executor (used by unit tests to avoid touching live compositor).
func (m *Manager) SetHyprctlRunner(fn func(args ...string) (string, error)) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if fn != nil {
		m.hyprctlRunner = fn
	} else {
		m.hyprctlRunner = defaultHyprctlRunner
	}
}

func (m *Manager) windowRulesLuaPath() string {
	return filepath.Join(m.hyprDir, "lua", "generated_window_rules.lua")
}

func (m *Manager) ensureWindowRulesFilesExist() {
	file := m.loadWindowRulesFile()
	if _, err := os.Stat(m.rulesFile); os.IsNotExist(err) {
		_ = m.saveWindowRulesFile(file)
	}
	luaPath := m.windowRulesLuaPath()
	if _, err := os.Stat(luaPath); os.IsNotExist(err) {
		_ = m.writeGeneratedWindowRulesLua(file.Rules)
	}
}

func (m *Manager) loadWindowRulesFile() WindowRulesFile {
	data, err := os.ReadFile(m.rulesFile)
	if err != nil {
		return WindowRulesFile{
			Version: 1,
			Rules:   DefaultSeedWindowRules(),
		}
	}
	var wf WindowRulesFile
	if err := json.Unmarshal(data, &wf); err != nil {
		m.log.Warn("window_rules.json okunamadı, varsayılan kurallar yükleniyor", "err", err)
		return WindowRulesFile{
			Version: 1,
			Rules:   DefaultSeedWindowRules(),
		}
	}
	if wf.Version <= 0 {
		wf.Version = 1
	}
	if wf.Rules == nil {
		wf.Rules = []WindowRule{}
	}
	return wf
}

func (m *Manager) saveWindowRulesFile(wf WindowRulesFile) error {
	if wf.Version <= 0 {
		wf.Version = 1
	}
	if wf.Rules == nil {
		wf.Rules = []WindowRule{}
	}
	if err := os.MkdirAll(filepath.Dir(m.rulesFile), 0755); err != nil {
		return err
	}
	data, err := json.MarshalIndent(wf, "", "  ")
	if err != nil {
		return err
	}
	tmpPath := m.rulesFile + ".tmp"
	if err := os.WriteFile(tmpPath, data, 0644); err != nil {
		return err
	}
	return os.Rename(tmpPath, m.rulesFile)
}

func (m *Manager) writeGeneratedWindowRulesLua(rules []WindowRule) error {
	luaPath := m.windowRulesLuaPath()
	if err := os.MkdirAll(filepath.Dir(luaPath), 0755); err != nil {
		return err
	}
	content := BuildWindowRulesLua(rules)
	tmpPath := luaPath + ".tmp"
	if err := os.WriteFile(tmpPath, []byte(content), 0644); err != nil {
		return err
	}
	return os.Rename(tmpPath, luaPath)
}

func (m *Manager) buildWindowRulesStateLocked(rules []WindowRule) *WindowRulesState {
	rulesCopy := make([]WindowRule, len(rules))
	copy(rulesCopy, rules)
	return &WindowRulesState{
		Rules:        rulesCopy,
		Templates:    BuiltInWindowRuleTemplates(),
		PendingApply: m.pendingRulesApply,
		GeneratedLua: BuildWindowRulesLua(rulesCopy),
		ConfigPath:   m.rulesFile,
		LuaPath:      m.windowRulesLuaPath(),
	}
}

func (m *Manager) emitWindowRulesLocked(state *WindowRulesState) {
	if m.onWindowRulesChange != nil {
		go m.onWindowRulesChange(state)
	}
}

// GetWindowRulesState returns the full window rules state including templates and generated Lua preview.
func (m *Manager) GetWindowRulesState() (*WindowRulesState, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	wf := m.loadWindowRulesFile()
	return m.buildWindowRulesStateLocked(wf.Rules), nil
}

// SaveWindowRule creates or updates a window rule, validates it, persists JSON + Lua,
// and either triggers hyprctl reload (autoApply=true) or marks pendingApply=true.
func (m *Manager) SaveWindowRule(rule WindowRule, autoApply bool) (*WindowRulesState, error) {
	m.mu.Lock()
	defer m.mu.Unlock()

	normalized, err := normalizeAndValidateWindowRule(rule)
	if err != nil {
		return nil, err
	}

	wf := m.loadWindowRulesFile()
	now := time.Now().UnixMilli()

	updated := false
	for i := range wf.Rules {
		if wf.Rules[i].ID == normalized.ID {
			if wf.Rules[i].CreatedAt > 0 {
				normalized.CreatedAt = wf.Rules[i].CreatedAt
			} else {
				normalized.CreatedAt = now
			}
			normalized.UpdatedAt = now
			wf.Rules[i] = normalized
			updated = true
			break
		}
	}
	if !updated {
		normalized.CreatedAt = now
		normalized.UpdatedAt = now
		wf.Rules = append(wf.Rules, normalized)
	}

	if err := m.saveWindowRulesFile(wf); err != nil {
		return nil, fmt.Errorf("window_rules.json kaydedilemedi: %w", err)
	}
	if err := m.writeGeneratedWindowRulesLua(wf.Rules); err != nil {
		return nil, fmt.Errorf("generated_window_rules.lua yazılamadı: %w", err)
	}

	if autoApply {
		if _, err := m.hyprctlRunner("reload"); err != nil {
			m.log.Warn("hyprctl reload sırasında uyarı", "err", err)
		}
		m.pendingRulesApply = false
	} else {
		m.pendingRulesApply = true
	}

	m.log.Info("Pencere kuralı kaydedildi", "id", normalized.ID, "isim", normalized.Name, "auto_apply", autoApply)
	state := m.buildWindowRulesStateLocked(wf.Rules)
	m.emitWindowRulesLocked(state)
	return state, nil
}

// DeleteWindowRule deletes a rule by ID.
func (m *Manager) DeleteWindowRule(id string, autoApply bool) (*WindowRulesState, error) {
	m.mu.Lock()
	defer m.mu.Unlock()

	id = strings.TrimSpace(id)
	if id == "" {
		return nil, fmt.Errorf("silinecek kural kimliği boş olamaz")
	}

	wf := m.loadWindowRulesFile()
	next := make([]WindowRule, 0, len(wf.Rules))
	found := false
	for _, r := range wf.Rules {
		if r.ID == id {
			found = true
			continue
		}
		next = append(next, r)
	}
	if !found {
		return nil, fmt.Errorf("kural bulunamadı: %s", id)
	}
	wf.Rules = next

	if err := m.saveWindowRulesFile(wf); err != nil {
		return nil, fmt.Errorf("window_rules.json güncellenemedi: %w", err)
	}
	if err := m.writeGeneratedWindowRulesLua(wf.Rules); err != nil {
		return nil, fmt.Errorf("generated_window_rules.lua yazılamadı: %w", err)
	}

	if autoApply {
		if _, err := m.hyprctlRunner("reload"); err != nil {
			m.log.Warn("hyprctl reload sırasında uyarı", "err", err)
		}
		m.pendingRulesApply = false
	} else {
		m.pendingRulesApply = true
	}

	m.log.Info("Pencere kuralı silindi", "id", id, "auto_apply", autoApply)
	state := m.buildWindowRulesStateLocked(wf.Rules)
	m.emitWindowRulesLocked(state)
	return state, nil
}

// ToggleWindowRule enables or disables a rule. When autoApply is true, attempts 0ms hyprctl eval
// via `_G.__ogsshell_window_rules[id]:set_enabled(bool)` and falls back to hyprctl reload if needed.
func (m *Manager) ToggleWindowRule(id string, enabled bool, autoApply bool) (*WindowRulesState, error) {
	m.mu.Lock()
	defer m.mu.Unlock()

	id = strings.TrimSpace(id)
	if id == "" {
		return nil, fmt.Errorf("kural kimliği boş olamaz")
	}

	wf := m.loadWindowRulesFile()
	found := false
	for i := range wf.Rules {
		if wf.Rules[i].ID == id {
			wf.Rules[i].Enabled = enabled
			wf.Rules[i].UpdatedAt = time.Now().UnixMilli()
			found = true
			break
		}
	}
	if !found {
		return nil, fmt.Errorf("kural bulunamadı: %s", id)
	}

	if err := m.saveWindowRulesFile(wf); err != nil {
		return nil, fmt.Errorf("window_rules.json güncellenemedi: %w", err)
	}
	if err := m.writeGeneratedWindowRulesLua(wf.Rules); err != nil {
		return nil, fmt.Errorf("generated_window_rules.lua yazılamadı: %w", err)
	}

	if autoApply {
		evalCode := fmt.Sprintf(
			`local r = _G.__ogsshell_window_rules and _G.__ogsshell_window_rules[%s]; if r then r:set_enabled(%t) else error("rule_handle_missing") end`,
			luaQuote(id), enabled,
		)
		out, err := m.hyprctlRunner("eval", evalCode)
		if err != nil || strings.Contains(strings.ToLower(out), "error") || strings.Contains(out, "rule_handle_missing") {
			// Fallback to full reload when the handle is not yet registered in the live Lua VM
			if _, relErr := m.hyprctlRunner("reload"); relErr != nil {
				m.log.Warn("hyprctl reload fallback uyarısı", "err", relErr)
			}
		}
		m.pendingRulesApply = false
	} else {
		m.pendingRulesApply = true
	}

	m.log.Info("Pencere kuralı durumu değiştirildi", "id", id, "enabled", enabled, "auto_apply", autoApply)
	state := m.buildWindowRulesStateLocked(wf.Rules)
	m.emitWindowRulesLocked(state)
	return state, nil
}

// ReorderWindowRules reorders rules according to the provided ID list (preserving any unlisted rules at the end).
func (m *Manager) ReorderWindowRules(ids []string, autoApply bool) (*WindowRulesState, error) {
	m.mu.Lock()
	defer m.mu.Unlock()

	if len(ids) == 0 {
		return nil, fmt.Errorf("sıralama listesi boş olamaz")
	}

	wf := m.loadWindowRulesFile()
	byID := make(map[string]WindowRule, len(wf.Rules))
	for _, r := range wf.Rules {
		byID[r.ID] = r
	}

	seen := make(map[string]bool, len(wf.Rules))
	reordered := make([]WindowRule, 0, len(wf.Rules))
	for _, id := range ids {
		if r, ok := byID[id]; ok && !seen[id] {
			reordered = append(reordered, r)
			seen[id] = true
		}
	}
	for _, r := range wf.Rules {
		if !seen[r.ID] {
			reordered = append(reordered, r)
		}
	}

	wf.Rules = reordered
	if err := m.saveWindowRulesFile(wf); err != nil {
		return nil, fmt.Errorf("window_rules.json güncellenemedi: %w", err)
	}
	if err := m.writeGeneratedWindowRulesLua(wf.Rules); err != nil {
		return nil, fmt.Errorf("generated_window_rules.lua yazılamadı: %w", err)
	}

	if autoApply {
		if _, err := m.hyprctlRunner("reload"); err != nil {
			m.log.Warn("hyprctl reload sırasında uyarı", "err", err)
		}
		m.pendingRulesApply = false
	} else {
		m.pendingRulesApply = true
	}

	m.log.Info("Pencere kuralları yeniden sıralandı", "adet", len(wf.Rules), "auto_apply", autoApply)
	state := m.buildWindowRulesStateLocked(wf.Rules)
	m.emitWindowRulesLocked(state)
	return state, nil
}

// DuplicateWindowRule clones an existing rule right after the original.
func (m *Manager) DuplicateWindowRule(id string, autoApply bool) (*WindowRulesState, error) {
	m.mu.Lock()
	defer m.mu.Unlock()

	id = strings.TrimSpace(id)
	wf := m.loadWindowRulesFile()
	idx := -1
	for i, r := range wf.Rules {
		if r.ID == id {
			idx = i
			break
		}
	}
	if idx == -1 {
		return nil, fmt.Errorf("kopyalanacak kural bulunamadı: %s", id)
	}

	// Deep clone via JSON round-trip to avoid sharing map/pointer references
	raw, err := json.Marshal(wf.Rules[idx])
	if err != nil {
		return nil, err
	}
	var cloned WindowRule
	if err := json.Unmarshal(raw, &cloned); err != nil {
		return nil, err
	}

	now := time.Now().UnixMilli()
	cloned.ID = fmt.Sprintf("wr_%d", now)
	cloned.Name = strings.TrimSpace(cloned.Name) + " (Kopya)"
	cloned.CreatedAt = now
	cloned.UpdatedAt = now

	next := make([]WindowRule, 0, len(wf.Rules)+1)
	next = append(next, wf.Rules[:idx+1]...)
	next = append(next, cloned)
	next = append(next, wf.Rules[idx+1:]...)
	wf.Rules = next

	if err := m.saveWindowRulesFile(wf); err != nil {
		return nil, fmt.Errorf("window_rules.json güncellenemedi: %w", err)
	}
	if err := m.writeGeneratedWindowRulesLua(wf.Rules); err != nil {
		return nil, fmt.Errorf("generated_window_rules.lua yazılamadı: %w", err)
	}

	if autoApply {
		if _, err := m.hyprctlRunner("reload"); err != nil {
			m.log.Warn("hyprctl reload sırasında uyarı", "err", err)
		}
		m.pendingRulesApply = false
	} else {
		m.pendingRulesApply = true
	}

	state := m.buildWindowRulesStateLocked(wf.Rules)
	m.emitWindowRulesLocked(state)
	return state, nil
}

// ApplyWindowRules regenerates generated_window_rules.lua and executes `hyprctl reload` to apply pending edits.
func (m *Manager) ApplyWindowRules() (*WindowRulesState, error) {
	m.mu.Lock()
	defer m.mu.Unlock()

	wf := m.loadWindowRulesFile()
	if err := m.writeGeneratedWindowRulesLua(wf.Rules); err != nil {
		return nil, fmt.Errorf("generated_window_rules.lua yazılamadı: %w", err)
	}
	if out, err := m.hyprctlRunner("reload"); err != nil {
		return nil, fmt.Errorf("hyprctl reload başarısız: %s (%w)", out, err)
	}

	m.pendingRulesApply = false
	m.log.Info("Tüm pencere kuralları Hyprland'e uygulandı", "adet", len(wf.Rules))
	state := m.buildWindowRulesStateLocked(wf.Rules)
	m.emitWindowRulesLocked(state)
	return state, nil
}

// GetActiveWindows queries `hyprctl clients -j` and returns currently open windows sorted by class/title.
func (m *Manager) GetActiveWindows() ([]ActiveWindowInfo, error) {
	out, err := m.hyprctlRunner("clients", "-j")
	if err != nil {
		return nil, fmt.Errorf("açık pencereler alınamadı: %w", err)
	}
	if strings.TrimSpace(out) == "" {
		return []ActiveWindowInfo{}, nil
	}

	type rawClient struct {
		Address      string `json:"address"`
		Class        string `json:"class"`
		InitialClass string `json:"initialClass"`
		Title        string `json:"title"`
		InitialTitle string `json:"initialTitle"`
		Workspace    struct {
			ID   int    `json:"id"`
			Name string `json:"name"`
		} `json:"workspace"`
		Monitor        int    `json:"monitor"`
		At             [2]int `json:"at"`
		Size           [2]int `json:"size"`
		Floating       bool   `json:"floating"`
		Fullscreen     int    `json:"fullscreen"`
		Pinned         bool   `json:"pinned"`
		XWayland       bool   `json:"xwayland"`
		Hidden         bool   `json:"hidden"`
		Visible        *bool  `json:"visible"`
		FocusHistoryID int    `json:"focusHistoryID"`
		PID            int    `json:"pid"`
		Mapped         bool   `json:"mapped"`
	}

	var clients []rawClient
	if err := json.Unmarshal([]byte(out), &clients); err != nil {
		return nil, fmt.Errorf("hyprctl clients JSON çözülemedi: %w", err)
	}

	res := make([]ActiveWindowInfo, 0, len(clients))
	for _, c := range clients {
		if !c.Mapped && c.Class == "" && c.Title == "" {
			continue
		}
		isVisible := !c.Hidden
		if c.Visible != nil {
			isVisible = *c.Visible
		}
		res = append(res, ActiveWindowInfo{
			Address:        c.Address,
			Class:          c.Class,
			InitialClass:   c.InitialClass,
			Title:          c.Title,
			InitialTitle:   c.InitialTitle,
			WorkspaceID:    c.Workspace.ID,
			WorkspaceName:  c.Workspace.Name,
			Monitor:        c.Monitor,
			At:             c.At,
			Size:           c.Size,
			Floating:       c.Floating,
			Fullscreen:     c.Fullscreen > 0,
			Pinned:         c.Pinned,
			XWayland:       c.XWayland,
			Hidden:         c.Hidden,
			Visible:        isVisible,
			FocusHistoryID: c.FocusHistoryID,
			PID:            c.PID,
		})
	}

	sort.Slice(res, func(i, j int) bool {
		ci := strings.ToLower(res[i].Class)
		cj := strings.ToLower(res[j].Class)
		if ci != cj {
			return ci < cj
		}
		return strings.ToLower(res[i].Title) < strings.ToLower(res[j].Title)
	})

	return res, nil
}

// =========================================================================
// Validation & Deterministic Hyprland 0.57.2 Lua Code Synthesis
// =========================================================================

func normalizeAndValidateWindowRule(r WindowRule) (WindowRule, error) {
	r.Name = strings.TrimSpace(r.Name)
	r.Description = strings.TrimSpace(r.Description)
	if r.Name == "" {
		return r, fmt.Errorf("kural adı boş olamaz")
	}

	r.ID = strings.TrimSpace(r.ID)
	if r.ID == "" {
		r.ID = fmt.Sprintf("wr_%d", time.Now().UnixMilli())
	} else {
		r.ID = ruleIDSanitRe.ReplaceAllString(r.ID, "_")
	}

	// Trim match fields
	r.Match.Class = strings.TrimSpace(r.Match.Class)
	r.Match.Title = strings.TrimSpace(r.Match.Title)
	r.Match.InitialClass = strings.TrimSpace(r.Match.InitialClass)
	r.Match.InitialTitle = strings.TrimSpace(r.Match.InitialTitle)
	r.Match.Workspace = strings.TrimSpace(r.Match.Workspace)
	r.Match.Tag = strings.TrimSpace(r.Match.Tag)

	hasMatch := r.Match.Class != "" ||
		r.Match.Title != "" ||
		r.Match.InitialClass != "" ||
		r.Match.InitialTitle != "" ||
		r.Match.Workspace != "" ||
		r.Match.Tag != "" ||
		r.Match.XWayland != nil ||
		r.Match.Float != nil ||
		r.Match.Fullscreen != nil ||
		r.Match.Pin != nil

	if !hasMatch {
		return r, fmt.Errorf("en az bir eşleşme kriteri (class, title vb.) belirtilmelidir")
	}

	// Validate regex fields so broken regex never breaks Hyprland config
	regexFields := []struct {
		label string
		val   string
	}{
		{"class", r.Match.Class},
		{"title", r.Match.Title},
		{"initial_class", r.Match.InitialClass},
		{"initial_title", r.Match.InitialTitle},
	}
	for _, rf := range regexFields {
		if rf.val == "" {
			continue
		}
		if _, err := regexp.Compile(rf.val); err != nil {
			return r, fmt.Errorf("geçersiz %s regex ifadesi: %v", rf.label, err)
		}
	}

	// Validate effects
	if r.Effects.Float && r.Effects.Tile {
		return r, fmt.Errorf("aynı kuralda hem 'float' hem 'tile' etkin olamaz")
	}

	r.Effects.Size.Width = strings.TrimSpace(r.Effects.Size.Width)
	r.Effects.Size.Height = strings.TrimSpace(r.Effects.Size.Height)
	if r.Effects.Size.Enabled {
		if r.Effects.Size.Width == "" || r.Effects.Size.Height == "" {
			return r, fmt.Errorf("boyut (size) kuralı etkinse genişlik ve yükseklik girilmelidir")
		}
	}

	r.Effects.Move.X = strings.TrimSpace(r.Effects.Move.X)
	r.Effects.Move.Y = strings.TrimSpace(r.Effects.Move.Y)
	if r.Effects.Move.Enabled {
		if r.Effects.Move.X == "" || r.Effects.Move.Y == "" {
			return r, fmt.Errorf("konum (move) kuralı etkinse X ve Y değerleri girilmelidir")
		}
	}

	r.Effects.Workspace = strings.TrimSpace(r.Effects.Workspace)
	r.Effects.Animation = strings.TrimSpace(r.Effects.Animation)
	r.Effects.SuppressEvent = strings.TrimSpace(r.Effects.SuppressEvent)
	r.Effects.IdleInhibit = strings.ToLower(strings.TrimSpace(r.Effects.IdleInhibit))

	switch r.Effects.IdleInhibit {
	case "", "none", "always", "focus", "fullscreen":
	default:
		return r, fmt.Errorf("geçersiz idle_inhibit değeri: %s", r.Effects.IdleInhibit)
	}

	if r.Effects.Opacity.Enabled {
		r.Effects.Opacity.Active = clampOpacity(r.Effects.Opacity.Active, 1.0)
		r.Effects.Opacity.Inactive = clampOpacity(r.Effects.Opacity.Inactive, r.Effects.Opacity.Active)
	}

	if r.Effects.BorderSize != nil && *r.Effects.BorderSize < 0 {
		z := 0
		r.Effects.BorderSize = &z
	}
	if r.Effects.Rounding != nil && *r.Effects.Rounding < 0 {
		z := 0
		r.Effects.Rounding = &z
	}

	// Sanitize raw_effects keys
	if len(r.Effects.RawEffects) > 0 {
		cleanRaw := make(map[string]string, len(r.Effects.RawEffects))
		for k, v := range r.Effects.RawEffects {
			key := strings.TrimSpace(k)
			val := strings.TrimSpace(v)
			if key == "" && val == "" {
				continue
			}
			if !luaIdentRegex.MatchString(key) {
				return r, fmt.Errorf("geçersiz ham Lua efekt anahtarı: %q (yalnızca harf, rakam ve _ kullanın)", key)
			}
			if key == "match" || key == "name" || key == "enabled" {
				return r, fmt.Errorf("%q ayrılmış alan adıdır, ham efekt olarak kullanılamaz", key)
			}
			cleanRaw[key] = val
		}
		if len(cleanRaw) > 0 {
			r.Effects.RawEffects = cleanRaw
		} else {
			r.Effects.RawEffects = nil
		}
	}

	return r, nil
}

func clampOpacity(v float64, fallback float64) float64 {
	if v <= 0 || math.IsNaN(v) || math.IsInf(v, 0) {
		return fallback
	}
	if v < 0.05 {
		return 0.05
	}
	if v > 1.0 {
		return 1.0
	}
	return math.Round(v*100) / 100
}

// BuildWindowRulesLua synthesizes a conflict-free Hyprland 0.57.2 Lua module
// storing rule handles in `_G.__ogsshell_window_rules` for 0ms live toggling.
func BuildWindowRulesLua(rules []WindowRule) string {
	var b strings.Builder
	b.WriteString("-- ==========================================================\n")
	b.WriteString("-- ogsShell Otomatik Üretilen Hyprland Pencere Kuralları\n")
	b.WriteString("-- Bu dosya Ayarlar uygulaması tarafından otomatik güncellenir.\n")
	b.WriteString("-- ==========================================================\n\n")
	b.WriteString("_G.__ogsshell_window_rules = {}\n")

	if len(rules) == 0 {
		b.WriteString("\n-- Henüz tanımlanmış pencere kuralı yok.\n")
		return b.String()
	}

	for _, r := range rules {
		b.WriteString("\n")
		b.WriteString(BuildSingleWindowRuleLua(r))
	}
	return b.String()
}

// BuildSingleWindowRuleLua renders a single WindowRule as a clean Lua `hl.window_rule(...)` block.
func BuildSingleWindowRuleLua(r WindowRule) string {
	var b strings.Builder
	safeComment := strings.ReplaceAll(r.Name, "\n", " ")
	b.WriteString(fmt.Sprintf("-- %s\n", safeComment))
	b.WriteString(fmt.Sprintf("_G.__ogsshell_window_rules[%s] = hl.window_rule({\n", luaQuote(r.ID)))
	b.WriteString(fmt.Sprintf("\tname = %s,\n", luaQuote("ogsshell-"+r.ID)))
	b.WriteString(fmt.Sprintf("\tenabled = %t,\n", r.Enabled))

	// match = { ... }
	b.WriteString("\tmatch = {\n")
	if r.Match.Class != "" {
		b.WriteString(fmt.Sprintf("\t\tclass = %s,\n", luaQuote(r.Match.Class)))
	}
	if r.Match.Title != "" {
		b.WriteString(fmt.Sprintf("\t\ttitle = %s,\n", luaQuote(r.Match.Title)))
	}
	if r.Match.InitialClass != "" {
		b.WriteString(fmt.Sprintf("\t\tinitial_class = %s,\n", luaQuote(r.Match.InitialClass)))
	}
	if r.Match.InitialTitle != "" {
		b.WriteString(fmt.Sprintf("\t\tinitial_title = %s,\n", luaQuote(r.Match.InitialTitle)))
	}
	if r.Match.Workspace != "" {
		b.WriteString(fmt.Sprintf("\t\tworkspace = %s,\n", luaQuote(r.Match.Workspace)))
	}
	if r.Match.Tag != "" {
		b.WriteString(fmt.Sprintf("\t\ttag = %s,\n", luaQuote(r.Match.Tag)))
	}
	if r.Match.XWayland != nil {
		b.WriteString(fmt.Sprintf("\t\txwayland = %t,\n", *r.Match.XWayland))
	}
	if r.Match.Float != nil {
		b.WriteString(fmt.Sprintf("\t\tfloat = %t,\n", *r.Match.Float))
	}
	if r.Match.Fullscreen != nil {
		b.WriteString(fmt.Sprintf("\t\tfullscreen = %t,\n", *r.Match.Fullscreen))
	}
	if r.Match.Pin != nil {
		b.WriteString(fmt.Sprintf("\t\tpin = %t,\n", *r.Match.Pin))
	}
	b.WriteString("\t},\n")

	// Structured effects
	e := r.Effects
	if e.Float {
		b.WriteString("\tfloat = true,\n")
	}
	if e.Tile {
		b.WriteString("\ttile = true,\n")
	}
	if e.Center {
		b.WriteString("\tcenter = true,\n")
	}
	if e.Pin {
		b.WriteString("\tpin = true,\n")
	}
	if e.Size.Enabled && e.Size.Width != "" && e.Size.Height != "" {
		wInt, wErr := strconv.Atoi(e.Size.Width)
		hInt, hErr := strconv.Atoi(e.Size.Height)
		if wErr == nil && hErr == nil && wInt > 0 && hInt > 0 {
			b.WriteString(fmt.Sprintf("\tsize = { %d, %d },\n", wInt, hInt))
		} else {
			b.WriteString(fmt.Sprintf("\tsize = %s,\n", luaQuote(e.Size.Width+" "+e.Size.Height)))
		}
	}
	if e.Move.Enabled && e.Move.X != "" && e.Move.Y != "" {
		b.WriteString(fmt.Sprintf("\tmove = %s,\n", luaQuote(e.Move.X+" "+e.Move.Y)))
	}
	if e.Workspace != "" {
		b.WriteString(fmt.Sprintf("\tworkspace = %s,\n", luaQuote(e.Workspace)))
	}
	if e.Opacity.Enabled {
		act := clampOpacity(e.Opacity.Active, 1.0)
		inact := clampOpacity(e.Opacity.Inactive, act)
		var opStr string
		if e.Opacity.Override {
			opStr = fmt.Sprintf("%.2f override %.2f override", act, inact)
		} else {
			opStr = fmt.Sprintf("%.2f %.2f", act, inact)
		}
		b.WriteString(fmt.Sprintf("\topacity = %s,\n", luaQuote(opStr)))
	}
	if e.NoBlur {
		b.WriteString("\tno_blur = true,\n")
	}
	if e.NoShadow {
		b.WriteString("\tno_shadow = true,\n")
	}
	if e.BorderSize != nil {
		b.WriteString(fmt.Sprintf("\tborder_size = %d,\n", *e.BorderSize))
	}
	if e.Rounding != nil {
		b.WriteString(fmt.Sprintf("\trounding = %d,\n", *e.Rounding))
	}
	if e.NoAnim {
		b.WriteString("\tno_anim = true,\n")
	}
	if e.Animation != "" {
		b.WriteString(fmt.Sprintf("\tanimation = %s,\n", luaQuote(e.Animation)))
	}
	if e.SuppressEvent != "" {
		b.WriteString(fmt.Sprintf("\tsuppress_event = %s,\n", luaQuote(e.SuppressEvent)))
	}
	if e.KeepAspectRatio {
		b.WriteString("\tkeep_aspect_ratio = true,\n")
	}
	if e.StayFocused {
		b.WriteString("\tstay_focused = true,\n")
	}
	if e.NoFocus {
		b.WriteString("\tno_focus = true,\n")
	}
	if e.IdleInhibit != "" {
		b.WriteString(fmt.Sprintf("\tidle_inhibit = %s,\n", luaQuote(e.IdleInhibit)))
	}
	if e.Fullscreen {
		b.WriteString("\tfullscreen = true,\n")
	}
	if e.Maximize {
		b.WriteString("\tmaximize = true,\n")
	}

	// Deterministic raw_effects escape hatch
	if len(e.RawEffects) > 0 {
		keys := make([]string, 0, len(e.RawEffects))
		for k := range e.RawEffects {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		for _, k := range keys {
			b.WriteString(fmt.Sprintf("\t%s = %s,\n", k, luaRawValue(e.RawEffects[k])))
		}
	}

	b.WriteString("})\n")
	return b.String()
}

func luaQuote(s string) string {
	var b strings.Builder
	b.WriteByte('"')
	for i := 0; i < len(s); i++ {
		switch s[i] {
		case '\\':
			b.WriteString(`\\`)
		case '"':
			b.WriteString(`\"`)
		case '\n':
			b.WriteString(`\n`)
		case '\r':
			b.WriteString(`\r`)
		case '\t':
			b.WriteString(`\t`)
		default:
			b.WriteByte(s[i])
		}
	}
	b.WriteByte('"')
	return b.String()
}

func luaRawValue(raw string) string {
	v := strings.TrimSpace(raw)
	if v == "true" || v == "false" {
		return v
	}
	if _, err := strconv.ParseInt(v, 10, 64); err == nil {
		return v
	}
	if f, err := strconv.ParseFloat(v, 64); err == nil && !math.IsNaN(f) && !math.IsInf(f, 0) {
		return v
	}
	return luaQuote(v)
}
