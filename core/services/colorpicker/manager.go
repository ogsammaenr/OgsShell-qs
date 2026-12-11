package colorpicker

import (
	"bytes"
	"fmt"
	"log/slog"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	"ogsShell/core/logger"
)

var (
	ansiEscapeRe = regexp.MustCompile(`\x1b\[[0-9;]*[a-zA-Z]`)
	hexColorRe   = regexp.MustCompile(`#[0-9a-fA-F]{6}`)
)

// ColorPickerManager defines the interface for hyprpicker execution and color history management.
type ColorPickerManager interface {
	PickColor(formatOverride string) (*ColorPickedPayload, error)
	GetState() ColorPickerState
	CopyColor(p CopyColorPayload) (string, error)
	ToggleFavorite(hexCode string) (ColorPickerState, error)
	DeleteColor(hexCode string, fromFavorites bool) (ColorPickerState, error)
	ClearHistory() (ColorPickerState, error)
	SetFormat(format string) (ColorPickerState, error)
	ReloadConfig() ColorPickerState
	SetUpdateCallback(func(state ColorPickerState))
	SetPickedCallback(func(payload ColorPickedPayload))
}

// RunnerFunc executes hyprpicker and returns the picked raw hex string (empty if canceled).
type RunnerFunc func(cfg ColorPickerConfig) (string, error)

// ClipboardFunc copies text to the Wayland clipboard.
type ClipboardFunc func(text string) error

// DefaultColorPickerManager implements ColorPickerManager using hyprpicker and wl-copy.
type DefaultColorPickerManager struct {
	mu           sync.RWMutex
	storage      *Storage
	cfg          ColorPickerConfig
	store        *PersistedStore
	isPicking    bool
	runPicker    RunnerFunc
	copyToClip   ClipboardFunc
	onUpdate     func(state ColorPickerState)
	onPicked     func(payload ColorPickedPayload)
	log          *slog.Logger
}

// NewDefaultColorPickerManager initializes the color picker service from disk.
func NewDefaultColorPickerManager() (*DefaultColorPickerManager, error) {
	return NewColorPickerManagerWithDeps(NewStorage(), defaultHyprpickerRunner, defaultClipboardCopy)
}

// NewColorPickerManagerWithDeps allows injecting custom storage/runners (used in tests).
func NewColorPickerManagerWithDeps(storage *Storage, runner RunnerFunc, clipper ClipboardFunc) (*DefaultColorPickerManager, error) {
	log := logger.Module("COLORPICKER")
	cfg := storage.LoadConfig()
	store, err := storage.LoadStore(cfg)
	if err != nil {
		log.Warn("Renk geçmişi yüklenemedi, boş başlatılıyor", "err", err)
	}

	return &DefaultColorPickerManager{
		storage:    storage,
		cfg:        cfg,
		store:      store,
		runPicker:  runner,
		copyToClip: clipper,
		log:        log,
	}, nil
}

func defaultHyprpickerRunner(cfg ColorPickerConfig) (string, error) {
	// NOTE: Do NOT pass -q/--quiet — in hyprpicker v0.4.x it suppresses stdout color output!
	args := []string{"-f", "hex", "-b"}
	if cfg.RenderInactive {
		args = append(args, "-r")
	}
	if cfg.ZoomScale >= 1 && cfg.ZoomScale <= 10 {
		args = append(args, "-s", strconv.Itoa(cfg.ZoomScale))
	}
	if cfg.LensRadius >= 40 && cfg.LensRadius <= 240 {
		args = append(args, "-u", strconv.Itoa(cfg.LensRadius))
	}

	cmd := exec.Command("hyprpicker", args...)
	var stdoutBuf, stderrBuf bytes.Buffer
	cmd.Stdout = &stdoutBuf
	cmd.Stderr = &stderrBuf
	err := cmd.Run()

	cleanOut := strings.TrimSpace(ansiEscapeRe.ReplaceAllString(stdoutBuf.String(), ""))
	cleanErr := strings.TrimSpace(ansiEscapeRe.ReplaceAllString(stderrBuf.String(), ""))

	// Search stdout (and fallback stderr) from the end for a valid #RRGGBB code.
	for _, src := range []string{cleanOut, cleanErr} {
		if src == "" {
			continue
		}
		matches := hexColorRe.FindAllString(src, -1)
		if len(matches) > 0 {
			return matches[len(matches)-1], nil
		}
	}

	// Empty output on Escape / right-click cancel.
	if cleanOut == "" && cleanErr == "" {
		return "", nil
	}
	if err != nil {
		return "", fmt.Errorf("hyprpicker hatası (%v): %s", err, cleanErr)
	}
	return "", nil
}

func defaultClipboardCopy(text string) error {
	cmd := exec.Command("wl-copy")
	cmd.Stdin = strings.NewReader(text)
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("wl-copy çalıştırma hatası: %w", err)
	}
	return nil
}

func (m *DefaultColorPickerManager) SetUpdateCallback(cb func(state ColorPickerState)) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.onUpdate = cb
}

func (m *DefaultColorPickerManager) SetPickedCallback(cb func(payload ColorPickedPayload)) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.onPicked = cb
}

func (m *DefaultColorPickerManager) snapshotStateLocked() ColorPickerState {
	histCopy := make([]ColorEntry, len(m.store.History))
	copy(histCopy, m.store.History)

	favCopy := make([]ColorEntry, len(m.store.Favorites))
	copy(favCopy, m.store.Favorites)

	return ColorPickerState{
		ActiveFormat: m.store.ActiveFormat,
		LowercaseHex: m.cfg.LowercaseHex,
		IsPicking:    m.isPicking,
		Config:       m.cfg,
		History:      histCopy,
		Favorites:    favCopy,
	}
}

func (m *DefaultColorPickerManager) emitUpdate(state ColorPickerState) {
	m.mu.RLock()
	cb := m.onUpdate
	m.mu.RUnlock()
	if cb != nil {
		cb(state)
	}
}

// GetState returns a thread-safe snapshot of current state.
func (m *DefaultColorPickerManager) GetState() ColorPickerState {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return m.snapshotStateLocked()
}

// PickColor launches hyprpicker, records the picked color, copies to clipboard, and broadcasts events.
func (m *DefaultColorPickerManager) PickColor(formatOverride string) (*ColorPickedPayload, error) {
	m.mu.Lock()
	if m.isPicking {
		m.mu.Unlock()
		m.log.Info("Renk seçici zaten aktif, ikinci çağrı yoksayıldı")
		return nil, nil
	}
	m.isPicking = true
	cfg := m.cfg
	stateOnStart := m.snapshotStateLocked()
	m.mu.Unlock()

	m.emitUpdate(stateOnStart)

	rawHex, runErr := m.runPicker(cfg)

	m.mu.Lock()
	m.isPicking = false

	if runErr != nil {
		stateAfter := m.snapshotStateLocked()
		m.mu.Unlock()
		m.emitUpdate(stateAfter)
		return nil, runErr
	}

	if strings.TrimSpace(rawHex) == "" {
		// Canceled by user
		stateAfter := m.snapshotStateLocked()
		m.mu.Unlock()
		m.emitUpdate(stateAfter)
		m.log.Info("Renk seçimi kullanıcı tarafından iptal edildi")
		return nil, nil
	}

	r, g, b, parseErr := ParseHex(rawHex)
	if parseErr != nil {
		stateAfter := m.snapshotStateLocked()
		m.mu.Unlock()
		m.emitUpdate(stateAfter)
		return nil, parseErr
	}

	canon := CanonicalHex(rawHex)
	isFav := false
	for _, f := range m.store.Favorites {
		if CanonicalHex(f.Hex) == canon {
			isFav = true
			break
		}
	}

	entry := BuildColorEntry(r, g, b, m.cfg.LowercaseHex, isFav, time.Now().UnixMilli())

	// Deduplicate in history and prepend
	filtered := make([]ColorEntry, 0, len(m.store.History)+1)
	filtered = append(filtered, entry)
	for _, h := range m.store.History {
		if CanonicalHex(h.Hex) == canon {
			continue
		}
		filtered = append(filtered, h)
	}
	if len(filtered) > m.cfg.MaxHistory {
		filtered = filtered[:m.cfg.MaxHistory]
	}
	m.store.History = filtered

	targetFormat := m.store.ActiveFormat
	if strings.TrimSpace(formatOverride) != "" {
		targetFormat = NormalizeFormat(formatOverride)
	}

	copiedVal := entry.FormatValue(targetFormat)
	secondaryVal := entry.SecondaryValue(targetFormat)

	if err := m.storage.SaveStore(m.store); err != nil {
		m.log.Warn("Renk geçmişi diske kaydedilemedi", "err", err)
	}

	payload := ColorPickedPayload{
		Entry:          entry,
		Format:         targetFormat,
		CopiedValue:    copiedVal,
		SecondaryValue: secondaryVal,
	}
	stateAfter := m.snapshotStateLocked()
	pickedCb := m.onPicked
	m.mu.Unlock()

	if err := m.copyToClip(copiedVal); err != nil {
		m.log.Warn("Seçilen renk panoya kopyalanamadı", "value", copiedVal, "err", err)
	}

	m.log.Info("Renk seçildi ve panoya kopyalandı", "hex", entry.Hex, "format", targetFormat, "copied", copiedVal)

	m.emitUpdate(stateAfter)
	if pickedCb != nil {
		pickedCb(payload)
	}

	return &payload, nil
}

// CopyColor copies an existing color (in the specified or active format) or raw value to clipboard.
func (m *DefaultColorPickerManager) CopyColor(p CopyColorPayload) (string, error) {
	m.mu.RLock()
	activeFmt := m.store.ActiveFormat
	lowercase := m.cfg.LowercaseHex
	m.mu.RUnlock()

	val := strings.TrimSpace(p.Value)
	if val == "" {
		if strings.TrimSpace(p.Hex) == "" {
			return "", fmt.Errorf("kopyalanacak renk belirtilmedi")
		}
		r, g, b, err := ParseHex(p.Hex)
		if err != nil {
			return "", err
		}
		fmtName := activeFmt
		if strings.TrimSpace(p.Format) != "" {
			fmtName = NormalizeFormat(p.Format)
		}
		entry := BuildColorEntry(r, g, b, lowercase, false, 0)
		val = entry.FormatValue(fmtName)
	}

	if err := m.copyToClip(val); err != nil {
		return "", err
	}
	m.log.Info("Renk panoya kopyalandı", "value", val)
	return val, nil
}

// ToggleFavorite adds or removes a color from the pinned favorites list.
func (m *DefaultColorPickerManager) ToggleFavorite(hexCode string) (ColorPickerState, error) {
	r, g, b, err := ParseHex(hexCode)
	if err != nil {
		return m.GetState(), err
	}
	canon := CanonicalHex(hexCode)

	m.mu.Lock()
	foundIdx := -1
	for i, f := range m.store.Favorites {
		if CanonicalHex(f.Hex) == canon {
			foundIdx = i
			break
		}
	}

	nowFav := false
	if foundIdx >= 0 {
		m.store.Favorites = append(m.store.Favorites[:foundIdx], m.store.Favorites[foundIdx+1:]...)
		nowFav = false
	} else {
		entry := BuildColorEntry(r, g, b, m.cfg.LowercaseHex, true, time.Now().UnixMilli())
		m.store.Favorites = append([]ColorEntry{entry}, m.store.Favorites...)
		nowFav = true
	}

	for i := range m.store.History {
		if CanonicalHex(m.store.History[i].Hex) == canon {
			m.store.History[i].Favorite = nowFav
		}
	}

	if err := m.storage.SaveStore(m.store); err != nil {
		m.log.Warn("Favori değişikliği kaydedilemedi", "err", err)
	}

	state := m.snapshotStateLocked()
	m.mu.Unlock()

	m.emitUpdate(state)
	return state, nil
}

// DeleteColor removes a color from history (and optionally from favorites).
func (m *DefaultColorPickerManager) DeleteColor(hexCode string, fromFavorites bool) (ColorPickerState, error) {
	canon := CanonicalHex(hexCode)
	if canon == "" {
		return m.GetState(), fmt.Errorf("silinecek renk kodu boş")
	}

	m.mu.Lock()
	if fromFavorites {
		nextFav := make([]ColorEntry, 0, len(m.store.Favorites))
		for _, f := range m.store.Favorites {
			if CanonicalHex(f.Hex) != canon {
				nextFav = append(nextFav, f)
			}
		}
		m.store.Favorites = nextFav
		for i := range m.store.History {
			if CanonicalHex(m.store.History[i].Hex) == canon {
				m.store.History[i].Favorite = false
			}
		}
	} else {
		nextHist := make([]ColorEntry, 0, len(m.store.History))
		for _, h := range m.store.History {
			if CanonicalHex(h.Hex) != canon {
				nextHist = append(nextHist, h)
			}
		}
		m.store.History = nextHist
	}

	if err := m.storage.SaveStore(m.store); err != nil {
		m.log.Warn("Renk silme kaydedilemedi", "err", err)
	}

	state := m.snapshotStateLocked()
	m.mu.Unlock()

	m.emitUpdate(state)
	return state, nil
}

// ClearHistory wipes all history entries while preserving pinned favorites.
func (m *DefaultColorPickerManager) ClearHistory() (ColorPickerState, error) {
	m.mu.Lock()
	m.store.History = []ColorEntry{}
	if err := m.storage.SaveStore(m.store); err != nil {
		m.log.Warn("Geçmiş temizleme kaydedilemedi", "err", err)
	}
	state := m.snapshotStateLocked()
	m.mu.Unlock()

	m.emitUpdate(state)
	return state, nil
}

// SetFormat updates the active color format and persists it.
func (m *DefaultColorPickerManager) SetFormat(format string) (ColorPickerState, error) {
	norm := NormalizeFormat(format)

	m.mu.Lock()
	m.store.ActiveFormat = norm
	if err := m.storage.SaveStore(m.store); err != nil {
		m.log.Warn("Aktif renk formatı kaydedilemedi", "err", err)
	}
	state := m.snapshotStateLocked()
	m.mu.Unlock()

	m.emitUpdate(state)
	return state, nil
}

// ReloadConfig re-reads config.json settings and refreshes hex casing and history cap live.
func (m *DefaultColorPickerManager) ReloadConfig() ColorPickerState {
	newCfg := m.storage.LoadConfig()

	m.mu.Lock()
	oldDefault := m.cfg.DefaultFormat
	m.cfg = newCfg

	// If default format changed in Settings App, also switch active format to match
	if newCfg.DefaultFormat != oldDefault {
		m.store.ActiveFormat = newCfg.DefaultFormat
	}

	// Reformat hex casing for existing entries
	for i := range m.store.History {
		e := m.store.History[i]
		m.store.History[i].Hex = FormatHex(e.R, e.G, e.B, newCfg.LowercaseHex)
	}
	for i := range m.store.Favorites {
		e := m.store.Favorites[i]
		m.store.Favorites[i].Hex = FormatHex(e.R, e.G, e.B, newCfg.LowercaseHex)
	}

	// Apply updated history cap
	if len(m.store.History) > newCfg.MaxHistory {
		m.store.History = m.store.History[:newCfg.MaxHistory]
	}

	_ = m.storage.SaveStore(m.store)
	state := m.snapshotStateLocked()
	m.mu.Unlock()

	m.emitUpdate(state)
	return state
}
