# OgsShell-qs System Architecture Reference

> **Notice:** This document serves as the master architectural reference for AI agents operating on `ogsShell-qs`. For comprehensive wikilinked Obsidian documentation, consult the `ogsShell-qs_brain/` vault.

---

## 1. Architectural Overview

`ogsShell-qs` is a modular, high-performance Wayland desktop shell designed for Hyprland. It features dual presentation modes (**Dynamic Island** and **Dynamic Notch**) built in Quickshell QML, configured dynamically via `config.json`, and powered by an asynchronous low-overhead Go daemon over a Unix Domain Socket IPC.

```text
┌────────────────────────────────────────────────────────┐
│               Linux Kernel & Subsystems                │
│  (/proc/stat, /proc/meminfo, /proc/net/dev, NVML/DRM)  │
└───────────────────────────┬────────────────────────────┘
                            │ Hardware Polling / D-Bus
┌───────────────────────────▼────────────────────────────┐
│              Go Backend Daemon (core/)                 │
│  - monitors.Manager (1s collection loop)               │
│  - services/wifi.WifiManager (D-Bus & Mock Clients)    │
│  - services/bluetooth.BluetoothManager (BlueZ D-Bus)   │
│  - Profile & Secrets Engine (WPA/WPA2/WPA3 PSK keys)   │
│  - cpu, ram, gpu, net, bluetooth monitoring routines   │
│  - ipc.Server (Unix Domain Socket Broadcaster)         │
│  - logger (ANSI structured slog handler)               │
└───────────────────────────┬────────────────────────────┘
                            │ NDJSON Stream
                            │ (/run/user/1000/ogs_shell.sock)
┌───────────────────────────▼────────────────────────────┐
│          Quickshell Frontend Shell (shell/)            │
│  - Config.qml (Dynamic config.json watcher singleton)  │
│  - Scope (Root container coordinating multi-windows)   │
│  - backdropWindow (LazyLoader click-outside dismiss)   │
│  - islandWindow (Unified Top Overlay: Island + Corners │
│    + TopRightTrayHUD + Lazy GameModeBar + explicit top │
│    exclusiveZone; single EGL surface, zero spacer win) │
│  - bottomCornersWindow (LazyLoader 14px bottom strip)  │
│  - bottomNotchWindow / power / snipping / inspector    │
│    (LazyLoader on-demand overlays: 0 MB RAM when idle) │
│  - WlSessionLock (Native Wayland Lock Screen + PAM)    │
│  - DynamicIsland (Island vs Notch presentation modes)  │
│  - DaemonIPC (Socket & SplitParser JSON receiver)      │
│  - Style.qml (Catppuccin & Pure OLED Black tokens)     │
└────────────────────────────────────────────────────────┘
```

---

## 2. WiFi, Ethernet & Network Management Service (`core/services/wifi/`)

* **Interface-Driven:** `wifi.WifiManager` interface abstracts NetworkManager D-Bus and Mock implementations for both Wi-Fi and Ethernet (kablolu ağ).
* **Embedded Authentication & KDED Suppression:** In-process headless `SecretAgent` answers credential queries directly from memory and returns `UserCanceled` upon missing cache rather than `NoSecrets`, strictly suppressing external desktop/KDE dialogs (`kded6` / `plasma-nm`).
* **Secrets Management:** `GetProfileSecrets` (`Settings.Connection.GetSecrets`) reads stored WPA passwords/keys; `UpdateProfileSecrets` updates stored credentials with `psk-flags: 0` (`NM_SETTING_SECRET_FLAG_NONE`).
* **Wired & DNS Management:** `GetWiredConnections` inspects Ethernet hardware devices (`DeviceType == 1`), carrier states, link speeds, and NetworkManager profiles (`802-3-ethernet`); `SetConnectionDNS` and `SetConnectionIPv6` persist DNS/IPv6 settings and reapply them live to both Wi-Fi and Ethernet active connections.
* **IPC Endpoints:** `scan_wifi`, `get_saved_wifi_profiles`, `get_wifi_secrets`, `connect_wifi`, `update_wifi_secrets`, `delete_wifi_profile`, `set_wifi_enabled`, `get_active_wifi`, `get_network_details`, `get_wired_connections`, `set_connection_dns`, `set_connection_ipv6`, `cleanup_duplicate_profiles`.

---

## 3. Bluetooth Management Service (`core/services/bluetooth/`)

* **Interface-Driven:** `bluetooth.BluetoothManager` interface abstracts BlueZ D-Bus (`org.bluez`) and in-memory mock implementations.
* **D-Bus Signal Subscriptions:** Reacts in real-time to `PropertiesChanged`, `InterfacesAdded`, and `InterfacesRemoved` signals on adapter and device objects.
* **IPC Broadcast:** Dispatches `bluetooth_update` events with adapter power, discovery state, and peripheral details (MAC, Name, Icon, Connected, Paired, RSSI).
* **IPC Endpoints:** `toggle_bluetooth`, `connect_bluetooth`, `disconnect_bluetooth`, `start_bluetooth_scan`, `stop_bluetooth_scan`, `get_bluetooth_state` / `get_bluetooth_devices`.

---

## 4. Alarm & Scheduler Service (`core/services/alarm/`)

* **Persistent JSON Storage:** Saves alarms to `$XDG_CONFIG_HOME/ogsShell/alarms.json` with atomic disk commits.
* **Low-Overhead Event Scheduling:** Calculates earliest upcoming trigger (one-shot or recurring weekdays) and sets a single `time.Timer` (zero busy-polling).
* **Audio Process Control:** Spawns `pw-play` (or `paplay`) while holding process references to allow instant killing upon dismiss or snooze.
* **Bento Cockpit Clock Suite (Frontend — `shell/components/widgets/clock/`):** Theme-reactive (`Style.*` + dynamic luminance contrast ink `ClockManager.contrastTextOn`) expanded `DynamicIsland` (`520×356`) Bento Cockpit with spring-animated theme-tinted segmented bar + live running dots, **Saat** dashboard (tabular `tnum` hero clock + day progress bar, 3 clickable live world clocks, next-alarm quick toggle tile, one-tap Pomodoro launcher tile), **Pomodoro** (live `Canvas` circular progress ring, phase pills, `25/5`·`50/10`·`15/3` presets, daily target stack), **Kronometre** (tabular counter + live fastest/average/slowest stats + highlighted lap feed), and **Alarmlar** (2×2 tactile Bento alarm grid + summary dock + `TimePicker` creation sheet).
* **IPC Endpoints:** `add_alarm`, `delete_alarm`, `toggle_alarm`, `snooze_alarm`, `dismiss_alarm`, `get_alarms`.

---

## 5. Calendar & Holiday Service (`core/services/calendar/`)

* **Turkish Holiday Engine:** Computes static national and Islamic religious holidays (Ramazan/Kurban + Arefeler) for accurate monthly matrix badges.
* **Persistent Event Storage:** Stores reminders/events in `$XDG_CONFIG_HOME/ogsShell/calendar_events.json` with atomic disk commits.
* **Low-Overhead Event Scheduling:** Calculates earliest upcoming reminder time and triggers PipeWire alert and `calendar_reminder_triggered` event.
* **Hybrid Cockpit Switcher Calendar Suite (Frontend — `shell/components/widgets/calendar/`):** Theme-reactive (`Style.*` + luminance contrast ink `CalendarHelper.contrastTextOn`) expanded `DynamicIsland` (`568×372`) split Bento Cockpit pairing a permanent left interactive month matrix (`MonthGridView.qml`, with inline 3×4 quick month/year jump popover, mouse-wheel month switching, multi-color category dots, weekend tinting, and national/religious/half-day Arefe holiday banners) with a dynamic spring-animated right switcher (`DayDetailView.qml`: **Gün** live agenda + quick-add bar, **Yaklaşan** chronological upcoming feed across all months via `$XDG_CONFIG_HOME/ogsShell/calendar_events.json` + IPC merge, **Tatiller** filterable annual holiday countdown list with live `sync_holidays` sync and click-to-jump navigation, and inline `EventEditorPane.qml` for create/edit with description, all-day toggle, scroll/click time steppers, theme-reactive semantic color tokens, and flexible reminder pills, while keeping the left month grid live for one-click date selection). Includes full keyboard navigation (`←↑↓→`, `PageUp/Dn`, `T`, `N`, `1/2/3`, `Esc`).
* **IPC Endpoints:** `get_calendar_month`, `add_calendar_event`, `update_calendar_event`, `delete_calendar_event`, `toggle_calendar_event`, `get_holidays`, `sync_holidays`.

---

## 6. Notification, DND & App Rules Service (`core/services/notifications/`)

* **Persistent History Storage:** Stores notification history in `$XDG_CONFIG_HOME/ogsShell/notifications.json` (max 100 entries).
* **Do Not Disturb (DND) Engine:** Global toggle suppressing transient Island HUD alerts while silently appending incoming alerts to history (critical urgency alerts bypass DND).
* **App-Specific Filtering Rules:** Custom per-app behaviors (`normal`, `mute`, `block`, `priority`) saved to `$XDG_CONFIG_HOME/ogsShell/notification_rules.json`.
* **3D Layered Cards Deck Architecture (Frontend):** Cascading notification stack visualising up to 3 physical depth tiers (Tier 1 @ 100%, Tier 2 @ 91% with +8-10px peek, Tier 3 @ 82% with +16-18px peek) with critical urgency preemption, synchronous dual-card slide transition (outgoing card translates `y: 0 -> -36px` while incoming card simultaneously translates `y: +36px -> 0px` over 260ms `OutCubic`), synchronized deck ascension (`shiftProgress: 0.0 -> 1.0` merging stacked card into notch bottom), modular `NotificationCardView`, hover pause, middle-click dismiss, right-click clear-all, left-click app focus/launch, and dynamic Wayland input envelope extension.
* **IPC Endpoints:** `add_notification`, `get_notifications`, `delete_notification`, `clear_notifications`, `mark_notification_read`, `toggle_dnd`, `get_dnd_state`, `set_notification_rule`, `delete_notification_rule`, `get_notification_rules`.

---

## 7. Clipboard History & Pinned Snippets Service (`core/services/clipboard/`)

* **Wayland & Cliphist Integration:** Queries and decodes clipboard entries from `cliphist` with `wl-copy` instant restore.
* **Pinned Favorites Storage:** Persists bookmarked snippets/templates in `$XDG_CONFIG_HOME/ogsShell/clipboard_pinned.json` with atomic disk commits.
* **Live Clipboard Watcher:** Background routine detects new clipboard items and broadcasts `clipboard_update` and `clipboard_item_copied` in real-time.
* **IPC Endpoints:** `get_clipboard_history`, `copy_clipboard_item`, `get_clipboard_content`, `delete_clipboard_item`, `clear_clipboard_history`, `pin_clipboard_item`, `unpin_clipboard_item`, `get_pinned_clipboard_items`.

---

## 8. Keyboard Layout Manager Service (`core/services/keyboard/`)

* **Hyprland IPC & Socket2 Listener:** Connects to `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock` and captures `activelayout>>` events when hardware hotkeys (`Super+Space`) are pressed.
* **Instant Synchronous Switching:** Invokes `hyprctl switchxkblayout all <target>` to update all physical/virtual input devices.
* **XKB Layout Database:** Parses system `/usr/share/X11/xkb/rules/evdev.lst` and maps layout codes to localized names.
* **Configuration Persistence:** Stores custom layout sets in `$XDG_CONFIG_HOME/ogsShell/keyboard_config.json`.
* **IPC Endpoints:** `get_keyboard_layout`, `switch_keyboard_layout`, `set_configured_layouts`, `get_available_system_layouts`.

---

## 9. Theme Management & Multi-App Dispatcher Service (`core/services/theme/`)

* **Dynamic JSON Palettes:** Auto-discovers and manages theme palettes in `$XDG_CONFIG_HOME/ogsShell/themes/`.
* **Type-Safe Concrete App Adapters:**
  - **Hyprland:** Instant border recoloring (`hyprctl keyword general:col.active_border`) and `colors.conf`.
  - **Kitty:** `current-theme.conf` sync, live Unix socket color reload (`kitten @ set-colors`) to preserve dynamic runtime font scales (`Ctrl+Shift++/-`), and fallback to `SIGUSR1`.
  - **Zed Editor:** In-place inode-preserving JSON patching of `"theme"` in `~/.config/zed/settings.json` and `themes/ogsshell.json`.
  - **Vesktop (Discord/Vencord):** Dual sync of `themes/ogsshell.theme.css` and `settings/quickCss.css` for instant hot-reloading.
  - **GTK 3 & GTK 4 / Libadwaita & XWayland:** Pre-deploys 7 named themes into `~/.local/share/themes/ogsShell-<id>/` (`gtk-3.0`, `gtk-4.0`, `index.theme`), neutralizes `~/.config/gtk-3.0/gtk.css` to prevent Priority 800 locks, dispatches dynamic `gtk-theme` across `gsettings` and `xfconf-query` (Thunar/XFCE) for 0ms live hot-reloading in running GTK3/GTK4 apps without restart, and generates `~/.config/xsettingsd/xsettingsd.conf` with `SIGHUP` reload / background daemon spawning for XWayland/X11 apps.
  - **Dolphin / Qt:** Dispatching `plasma-apply-colorscheme` or `kdeglobals`.
  - **IntelliJ IDEA / JetBrains:** `colors/<SchemeName>.icls` deployment and `options/colors.scheme.xml` dynamic patch.
  - **Android Studio:** `~/.config/Google/AndroidStudio*`, Flatpak, and Snap config auto-discovery with `colors/<SchemeName>.icls` deployment and atomic `options/colors.scheme.xml` update.
  - **Tmux:** Multi-location `current-theme.conf` sync, `minimal-tmux-status` live reload and client refresh.
  - **Starship Prompt:** Dynamic synthesis of `~/.config/starship.toml` via template concatenation (`base.toml` + `palettes/<theme>.toml`) for instant zero-restart cross-shell prompt recoloring.
* **Concurrent Error-Isolated Dispatcher:** Applies theme updates in parallel goroutines.
* **Frontend Dual Persistence Sync:** When `set_active_theme` is dispatched, the shell synchronizes both `$XDG_CONFIG_HOME/ogsShell/theme_config.json` and `config.json` (`Config.updateTheme()`), ensuring zero cold-boot race conditions and keeping the active palette consistent from t=0ms across restarts.
* **IPC Endpoints:** `get_theme_state`, `get_available_themes`, `set_active_theme`, `save_custom_theme`, `delete_custom_theme`, `toggle_theme_adapter`.

---

## 10. App Launcher Subsystem (`core/services/launcher/`)

* **In-Memory Sub-Millisecond Search:** Thread-safe (`sync.RWMutex`) in-memory application index with multi-tier weighted scoring.
* **Intelligent Typo-Tolerance & Acronyms:** Zero-heap-allocation Damerau-Levenshtein fuzzy matching, acronym resolution (`gimp` -> `GNU Image Manipulation Program`), and category matching.
* **Real-Time Directory Watcher:** Debounced (150ms) `fsnotify` monitor watching `/usr/share/applications`, `~/.local/share/applications`, and Flatpak export paths.
* **Detached Process Execution:** Spawns applications via `systemd-run --user --scope` with fallback to `syscall.SysProcAttr{Setsid: true}`.
* **Instant Math & Currency Engine (Frontend):** Embedded zero-`eval()` math engine (`MathEvaluator.js`) and offline-first currency engine (`CurrencyEngine.qml`) caching to `$XDG_CONFIG_HOME/ogsShell/currency_rates.json` (>12h background Frankfurter + Binance sync), rendering high-contrast `HeroResultCard` with instant clipboard copy (`DaemonIPC.copyClipboardItem` + `wl-copy`).
* **IPC Endpoints:** `search_apps`, `list_apps`, `launch_app`, `reindex_apps`, `toggle_launcher`, `open_launcher`, `close_launcher`.

---

## 11. Currency Exchange Service (`core/services/currency/`)

* **Low-Footprint Native Daemon Subsystem:** Fully native Go HTTP background synchronization engine completely free of external scripting or Python runtimes.
* **Dual Telemetry & Cryptocurrencies:** Polls Frankfurter API for global fiat pairs (TRY, EUR, USD, GBP, CHF, JPY, CAD, AUD, etc.) and Binance Public Ticker for crypto (BTC, ETH, SOL).
* **Atomic Inode-Preserving Caching:** Commits exchange rates atomically to `$XDG_CONFIG_HOME/ogsShell/currency_rates.json`.
* **Dynamic Configuration Sync:** Configurable via `shell/config.json` (`currency.sync_interval_min`, default: 30m; `currency.default_target`, default: `"TRY"`).
* **IPC Endpoints:** `get_currency_rates`, `sync_currency_rates`, `reload_currency_config`.

---

## 11.5. Weather Forecast & Geocoding Service (`core/services/weather/`)

* **Zero-Key Open-Meteo Forecast & Air Quality Telemetry:** Native Go HTTP background scheduler fetching current weather, 24-hour hourly forecast, 7-day daily forecast, and concurrent European AQI (`PM2.5`, `PM10`, `O₃`) from Open-Meteo APIs plus localized city search via Open-Meteo Geocoding API.
* **IP Geolocation, İzmir Fallback & Smart Alerts:** On first boot with no saved cities, auto-detects city via IP geolocation (`ipwho.is` with `ip-api.com` fallback), gracefully falling back to **İzmir** (`38.4237, 27.1428`) when offline or unavailable. When `weather.alerts_enabled` is enabled, evaluates upcoming 1–2 hour slots for newly arriving storm/snow/rain and dispatches 3-hour cooldown-protected notifications through `core/services/notifications/`.
* **Atomic Offline-First Persistence:** Persists active city, saved cities, and last forecast/AQI snapshot atomically to `$XDG_CONFIG_HOME/ogsShell/weather_state.json`.
* **Dynamic Configuration Sync:** Configurable via `config.json` and `settings_app/pages/SystemPage.qml` (`weather.enabled`, `weather.unit`, `weather.wind_unit`, `weather.sync_interval_min`, `weather.alerts_enabled`).
* **UI Surfaces:** Embedded Apple HIG `WeatherView.qml` sub-view inside `ControlCenterView` (`548×440`, animated atmospheric Hero Canvas, interactive hover-scrubbable 24h temperature sparkline, 7-day range bars, Animated Sun Arc Canvas + AQI gauge card; opens exclusively from Control Center `weather` tile or `ogsshell weather` CLI with zero IDLE/HOVER indicator), live responsive Control Center `weather` tile (`ControlCenterTile.qml`), and toggleable `compact`/`detailed` Lock Screen pill directly beneath the date (`LockScreenSurface.qml` + `LockScreenPage.qml`).
* **IPC Endpoints:** `get_weather`, `refresh_weather` / `sync_weather`, `search_weather_cities`, `set_weather_city`, `add_weather_city`, `remove_weather_city`, `detect_weather_location`, `reload_weather_config`, `toggle_weather`, `open_weather`.

---

## 11.6. Color Picker Service (`core/services/colorpicker/` & `hyprpicker`)

* **Native `hyprpicker` Integration:** Spawns Wayland's `hyprpicker -f hex -b` (without `-q`, which suppresses stdout color output in `hyprpicker v0.4.x`) with config-driven flags (`-r` render inactive monitors, `-s <1..10>` zoom scale, `-u <40..240>` lens radius), single-instance concurrency protection, and graceful cancellation handling.
* **Pure-Go Color Space Engine:** Converts sRGB pixels into `HEX` (uppercase/lowercase configurable), `RGB`, `HSL`, and CSS Color 4 `OKLCH`, immediately copying the active format (or one-shot CLI override) via `wl-copy`.
* **Atomic Persistent History & Favorites:** Commits deduplicated color history (pruned to `max_history`, default 30) and never-pruned pinned favorites atomically to `$XDG_CONFIG_HOME/ogsShell/color_history.json`.
* **Dynamic Configuration & Settings App:** Configurable live via `config.json` (`color_picker.*`) and `settings_app/pages/SystemPage.qml`.
* **UI Surfaces:**
  - **Dynamic Island `TRANSIENT` Swatch Card (4s):** Rich `type: "color"` card on `NotificationCardView.qml` displaying a rounded color swatch, copied primary code, secondary format, subtle audio feedback, DND bypass, and click-to-open `ColorPickerView`.
  - **Control Center Tile & Studio Sub-View (`ColorPickerView.qml`, `500×360`):** Optional `color_picker` catalog tile (left-click opens Studio/History; right-click collapses island and launches `hyprpicker`), featuring a Hero swatch card with WCAG 2.1 dark/light contrast ratios, 2×2 one-click format tiles, 7-step lighter/darker shade strip, and tabbed History/Favorites swatch grid.
  - **Bottom Command Notch & CLI:** `:color [hex|rgb|hsl|oklch|history]` / `:pick` / `:colors` in `BottomCommandNotch.qml` and `ogsshell color [hex|rgb|hsl|oklch|history]` / `ogsshell colors` in `scripts/ogsshell.sh`.
* **IPC Endpoints:** `pick_color`, `get_color_history`, `copy_color`, `toggle_favorite_color`, `delete_color_item`, `clear_color_history`, `set_color_format`, `reload_color_picker_config`, `toggle_color_picker`, `open_color_picker`.

---

## 12. Screen Capture, OCR & Recording Engine (`core/services/capture/`)

* **Instant Screen Freeze:** Captures an instant full-screen still to `/tmp/ogs_freeze.png` via `grim` upon snipping activation.
* **Cropped & Fullscreen Screenshot:** Executes `grim -g "<geom>"` (or fullscreen), persists timestamped PNG to `$HOME/Pictures/Screenshots/screenshot_YYYY-MM-DD_HH-mm-ss.png`, and copies directly to Wayland clipboard (`wl-copy --type image/png`).
* **Optical Character Recognition (OCR):** Cuts target geometry to `/tmp/ogs_ocr.png`, runs `tesseract /tmp/ogs_ocr.png stdout -l tur+eng`, copies recognized text to system clipboard, and dispatches `ocr_completed` event with HUD summary preview.
* **Low-Overhead Screen Recording:** Spawns `wf-recorder -g "<geom>" -f $HOME/Videos/Recordings/recording_YYYY-MM-DD_HH-mm-ss.mp4` in a dedicated process group, emits 1-second duration ticks (`recording_state_update`), and cleanly terminates via `syscall.SIGINT` to ensure atomic MP4 moov atom header finalization.
* **External Annotator Integration:** Launches `gradia <file_path>` detached via `systemd-run --user --scope` with `Setsid` fallback.
* **IPC Endpoints:** `freeze_screen`, `capture_screenshot`, `capture_ocr`, `start_recording`, `stop_recording`, `open_annotator`.

### 12.1. Dynamic Island Capture Integration (`shell/components/island/`)

* **Screenshot Thumbnail Notification (TRANSIENT 5s):** Upon `screenshot_captured` event, `DynamicIsland.qml` plays a camera shutter sound via `AudioFeedbackService.playShutterSound()`, then enqueues a rich notification with a rounded `Image` thumbnail preview of the screenshot, "Ekran Görüntüsü Alındı" summary, filename body text, and a trailing ✏️ edit pencil icon button.
* **OCR Text Card (TRANSIENT 5s):** Upon `ocr_completed` event, enqueues a notification with 🔍 magnifier icon, "OCR Metin Tanıma" summary, and an italic snippet of the recognized text in the body.
* **Live Recording Pill:** When `ipc.isRecording` is `true` (and `recordingPillDismissed` is `false`), the island's `mainBarLayer` hides and `recordingLayer` appears with a pulsing red dot (🔴 `SequentialAnimation`), live `mm:ss` timer counter bound to `ipc.recordingDuration`, 🎙 mic icon, and a hover-revealed `[⏹ Kaydı Bitir]` stop button.
* **Recording & Gradia Actions:** Left-clicking on a screenshot notification triggers `ipc.openAnnotator(filePath)` via the notification's action callback, opening the image in Gradia for annotation. During recording, clicking `[⏹ Kaydı Bitir]` stops recording (`ipc.stopRecording()`), left-clicking anywhere else on the island/notch dismisses the recording pill back to the normal clock bar (`recordingPillDismissed = true`) without stopping the recording, and middle-clicking stops the recording **only** while the island/notch is in `HOVER` state (`stateMode === "HOVER" && isIslandHovered`).
* **SpringAnimation Physics:** All island width/height transitions use `SpringAnimation { spring: 28.0; damping: 0.78; epsilon: 0.01 }` per `.agents/AGENTS.md` directive.
* **State Priority:** `EXPANDED_APP > RECORDING / TRANSIENT > HOVER > IDLE`. Recording layer only displays in non-EXPANDED, non-TRANSIENT modes.

---

## 13. Hyprland Unified Appearance, 0.57 Blur Studio & 7-Leaf Animation Engine (`core/services/hyprland/`)

* **Single Source of Truth (`~/.config/ogsShell/hyprland_config.json`):** Stores active Appearance (border, gaps, rounding, squircle, shadow, opacity, Hyprland 0.57.2 11-variant Blur Studio), 7 independent Animation leaves (`windowsIn`, `windowsOut`, `windowsMove`, `workspaces`, `layers`, `fade`, `border`), Game Mode state, and built-in + custom presets.
* **Conflict-Free Lua Synthesis:** Atomically generates `~/.config/hypr/lua/generated_appearance.lua` and `generated_animations.lua` loaded by `~/.config/hypr/hyprland.lua` (preserving all user `core/`, `monitors/`, and `themes/` files untouched).
* **0ms Live Auto-Save (`hyprctl eval`):** Every slider, blur variant switch, or individual animation edit pushes live via `hyprctl eval` with zero compositor flicker and auto-persists to disk.
* **Hyprland 0.57.2 Blur Studio:** Supports all 11 native shader blur variants (`kawase`, `acrylic`, `frost`, `prism`, `haze`, `aurora`, `water`, `ripple`, `drops`, `heat_shimmer`, `fluid_jar`) with variant-specific parameters plus core blur knobs.
* **Custom Bezier Curve Discovery:** Saves custom curves to `~/.config/hypr/lua/profiles/animations/custom_curves.lua` and auto-discovers all curves from `curves.lua` + `custom_curves.lua` for every animation row.
* **IPC Endpoints:** `get_hypr_state`, `set_hypr_profile`, `preview_hypr_eval`, `save_custom_curve`, `save_custom_border`, `apply_hypr_appearance`, `apply_hypr_animations`, `apply_hypr_preset`, `save_hypr_preset`, `delete_hypr_preset`, `set_hypr_gamemode`, `get_window_rules`, `save_window_rule`, `delete_window_rule`, `toggle_window_rule`, `reorder_window_rules`, `duplicate_window_rule`, `apply_window_rules`, `get_active_windows`, `start_window_pick`, `window_picked`.
* **Hyprland 0.57.2 Window Rules Engine (`core/services/hyprland/rules_*.go`):** Persists ordered window rules in `$XDG_CONFIG_HOME/ogsShell/window_rules.json` (versioned schema), validates regex & Lua identifiers before committing, and atomically synthesizes `~/.config/hypr/lua/generated_window_rules.lua` (loaded via `pcall(require, "lua.generated_window_rules")` in `hyprland.lua`) using `_G.__ogsshell_window_rules[id]` handles for 0ms `hyprctl eval` toggling. Supports user-configurable Auto vs Manual apply mode (`settings_app.window_rules_apply_mode` in `config.json`), active client discovery (`hyprctl clients -j`), and cross-process screen window picking via `WindowInspectorOverlay`.
* **Quickshell Game Mode Simple Bar (`shell/components/bar/GameModeBar.qml`):** Reactively activates via `Loader` inside `islandWindow` whenever `ipc.hyprState.config.game_mode && Config.gameModeSimpleBar` is true. Renders a zero-animation, zero-shader flat top bar (Left: Game Mode exit icon + per-monitor pill/dot workspaces; Left-of-Center: active MPRIS media capsule; Center: clock & date; Right-of-Center: CPU/GPU/RAM/Net telemetry; Right: inline System Tray capsule with zero-animation tray drawer & right-click close popover, Ethernet/Wi-Fi, Bluetooth, and unread notification counter), suppresses screen corners, shadows, corner HUDs, and transient notification pop-ups (accumulating unread count in the right badge), and keeps `EXPANDED` modals (App Launcher, Control Center, Clock, Calendar, Media, Keyring) usable in flat zero-animation mode directly beneath the bar.

---

## 14. GNOME Keyring Prompter & Security Modal Subsystem (`services/keyring_prompter/` & `core/services/keyring/`)

* **Standalone C Helper Agent (`bin/ogsshell-keyring-prompter`):** Built with `libgcr-3` (`GcrSystemPrompter` & `GcrPromptIface`) and `json-glib-1.0`. Claims session D-Bus names `org.gnome.keyring.SystemPrompter` and `org.gnome.keyring.PrivatePrompter`, strictly suppressing external GTK dialogs (`/usr/lib/gcr-prompter`).
* **Zero-Cgo Supervised IPC Bridge:** Go daemon supervises the C prompter as a child process over standard I/O pipes (stdin/stdout), reading prompt requests and writing responses without Cgo overhead or memory contamination.
* **Diffie-Hellman Secret Exchange:** Password transmissions to `gnome-keyring-daemon` utilize GNOME's encrypted `GcrSecretExchange` transport protocol across the D-Bus boundary.
* **Native Dynamic Island Security Modal (`KeyringPromptModal.qml`):** Upon prompt request, Dynamic Island morphs via `SpringAnimation` into a security prompt with `WlrKeyboardFocus.Exclusive`, multi-stage zero-click input auto-focus (`grabInputFocus` with compositor retry timer), password masking, show/hide toggle, caps lock warning, and auto-remember toggles.
* **IPC Endpoints:** `keyring_submit_response`, `keyring_confirm_response`, `keyring_cancel_response` Actions; `keyring_prompt_requested`, `keyring_prompt_dismissed` Broadcast Events.

---

## 15. Unified CLI Management Architecture (`ogsshell.sh`)

* **Single Consolidated Entrypoint:** All lifecycle management (`run`, `run_backend`, `run_frontend`, `reload`, `stop`, `status`), IPC triggers (`launcher`, `settings`, `bottom_notch`, `cc`, `wifi`, `bluetooth`, `mixer`, `calendar`, `clock`, `media`, `notif`, `power`, `lock`, `themes`, `weather`, `color`, `colors`, `dnd`, `switch_layout`, `next_wallpaper`, `inspect`, `tray_close`), dynamic volume control (`volume up/down/set/mute/clamp/get` respecting `config.json` `audio.over_amplification` 100%/150% limit), and developer utilities (`preview_starship`) are consolidated into a single executable script (`scripts/ogsshell.sh`).
* **Canonical Installation Location:** Deployed to `$XDG_CONFIG_HOME/ogsShell/ogsshell.sh` (`~/.config/ogsShell/ogsshell.sh`) with `ogs.sh` symlink and exposed system-wide via `~/.local/bin/ogsshell`.
* **System Autostart & Socket Readiness Handshake:** `cmd_run` employs incremental Go compilation avoidance (skipping `go build` when `bin/ogsshell-core` is up to date), log rotation (`/tmp/ogsshell-core.prev.log`), and an extended 10-second IPC socket readiness polling loop before launching Quickshell, preventing cold-boot race conditions.
* **Fully Detached Background Reload (`cmd_reload`):** Uses `spawn_detached` (`setsid -f systemd-run --user --scope` with `setsid -f` / `nohup` fallbacks) to restart `quickshell -p shell` (preserving open `settings_app` instances via `stop_shell_quickshell`) and optionally `ogsshell-core` (`--full` or when missing/stale socket) completely detached from the caller's TTY and cgroup (`PPID=1`, `TTY=?`, rotated `/tmp/ogsshell-frontend.log`), returning immediately after confirming the new PID.
* **Shell Auto-Completion Support:** Native context-aware Tab completion for both Zsh (`~/.config/zsh/custom/ogsshell.zsh`) and Bash (`~/.local/share/bash-completion/completions/ogsshell`), providing command and multi-argument subview completions for `ogsshell`, `ogsshell.sh`, `ogs`, and `ogs.sh`.
* **Standalone Settings App (`settings_app/`):** Independent Quickshell `FloatingWindow` application (`app-id: ogs-settings`, default `980×680`, dynamic `minimumSize: Qt.size(Math.max(780, Config.settingsAppSidebarWidth + 520), 540)`, dynamically configurable) featuring grouped sidebar navigation with live search, floating toast feedback, `Loader`-based lazy pages, reusable dynamically-grouped & searchable system font picker (`SettingsFontPicker.qml` via `Qt.fontFamilies()`), and 12 complete configuration tabs grouped across **Kabuk ve Görünüm**, **Hyprland** (`Görünüm ve Animasyon` `HyprlandPage.qml` & `Pencere Kuralları` `WindowRulesPage.qml` + `WindowRuleEditor.qml`), **Bağlantı ve Donanım**, and **Sistem** (`AppSettingsPage.qml` now also configures `window_rules_apply_mode`: `auto` vs `manual`).

---

## 16. Obsidian Brain Vault Reference Map

* **`01-Architecture/`**: `[[System-Architecture]]`, `[[Project-Structure]]`, `[[Backend-Endpoints-Reference]]`, `[[IPC-Socket-Schema]]`, `[[Apple-Dynamic-Island-HIG]]`, `[[Apple-HIG-Minimal-Design-System]]`, `[[Dynamic-Notch-Design-Specification]]`, `[[Dynamic-Island-Physics-State-Machine]]`, `[[Configuration-System-Spec]]`, `[[Configuration-Themes-Spec]]`
* **`02-Services/`**: `[[Go-Daemon-Core]]`, `[[Keyring-Prompter-Service]]`, `[[Hyprland-Profile-Service]]`, `[[Capture-Service]]`, `[[Color-Picker-Service]]`, `[[Currency-Service]]`, `[[Weather-Service]]`, `[[App-Launcher-Service]]`, `[[Theme-Service]]`, `[[Keyboard-Service]]`, `[[Clipboard-Service]]`, `[[Notification-Service]]`, `[[Wifi-Client-Service]]`, `[[Bluetooth-Service]]`, `[[Alarm-Service]]`, `[[Calendar-Service]]`, `[[Audio-Feedback-Service]]`, `[[SysMetrics-Service]]`, `[[CPU-Monitor-Service]]`, `[[RAM-Monitor-Service]]`, `[[GPU-Monitor-Service]]`, `[[Network-Monitor-Service]]`, `[[Logger-Service]]`, `[[IPC-Server-Service]]`
* **`03-UI-Components/`**: `[[Shell-Root-PanelWindow]]`, `[[Dynamic-Island-Component]]`, `[[Game-Mode-Bar-Component]]`, `[[Lock-Screen-Component]]`, `[[Keyring-Prompt-Modal]]`, `[[Bottom-Command-Notch]]`, `[[Snipping-Overlay-Component]]`, `[[Window-Inspector-Overlay]]`, `[[Window-Rules-Page-Component]]`, `[[Notification-Card-View]]`, `[[Notification-Deck-Background]]`, `[[Screen-Corners-Component]]`, `[[Corner-Island-HUD-Component]]`, `[[Top-Right-Tray-HUD-Component]]`, `[[App-Launcher-Widget]]`, `[[Power-Overlay-Component]]`, `[[Clock-Widget]]`, `[[Clock-Suite-View]]`, `[[Clock-Manager]]`, `[[Calendar-Widget]]`, `[[Time-Picker-Component]]`, `[[Media-Widget]]`, `[[Media-Player-View]]`, `[[Audio-Mixer-View]]`, `[[Weather-View]]`, `[[Color-Picker-View]]`, `[[Connectivity-Status-Widget]]`, `[[Workspace-Indicator-Widget]]`, `[[Control-Center-Widget]]`, `[[Pinned-Metrics-Widget]]`, `[[Settings-Application-Component]]`, `[[Style-Design-Tokens]]`, `[[Daemon-IPC-Client]]`
* **`04-Agent-Rules/`**: `[[Go-Coding-Style]]`, `[[QML-Best-Practices]]`, `[[Agent-Workflow-Directives]]`

