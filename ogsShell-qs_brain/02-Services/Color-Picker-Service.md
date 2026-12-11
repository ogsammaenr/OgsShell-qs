---
title: "Color Picker Service (hyprpicker & Go Daemon)"
type: service
tags:
  - color-picker/hyprpicker
  - go/daemon
  - wayland/clipboard
  - ipc/socket
status: active
---

# Color Picker Service (hyprpicker & Go Daemon)

Go daemon subsystem that integrates Wayland's native `hyprpicker` screen color picker with `ogsShell-qs`, providing pure-Go multi-format color conversion (`HEX`, `RGB`, `HSL`, `OKLCH`), `wl-copy` clipboard integration, atomic persistent history and favorites storage, and Unix Domain Socket IPC broadcasting.

> [!NOTE]
> `hyprpicker` handles ultra-fast (~20ms) `wlr-screencopy` pixel picking directly on Wayland while the Go service owns single-instance concurrency control, color space math, clipboard synchronization, and atomic disk persistence at `$XDG_CONFIG_HOME/ogsShell/color_history.json`.

## Purpose & Architecture

1. **Native `hyprpicker` Execution:**
   - Spawns `hyprpicker -f hex -b` (omitting `-q` because `hyprpicker v0.4.x` suppresses stdout color output under `--quiet`) with configurable flags read from `$XDG_CONFIG_HOME/ogsShell/config.json`:
     - `-r` (`render_inactive`, default `true`)
     - `-s <zoom_scale>` (`1..10`, default `5`)
     - `-u <lens_radius>` (`40..240`, default `100`)
   - Enforces a single-instance mutex/guard so overlapping trigger requests do not spawn competing pickers.
   - Treats user cancellation (`Esc` / right-click / empty stdout) gracefully without error spam or stale broadcasts.
2. **Pure-Go Color Space Engine:**
   - Parses `#RRGGBB` into `R`, `G`, `B` (`0..255`) and computes:
     - `hex`: `#A7C080` (or lowercase `#a7c080` when `lowercase_hex: true`)
     - `rgb`: `rgb(167, 192, 128)`
     - `hsl`: `hsl(83, 34%, 63%)`
     - `oklch`: `oklch(0.774 0.088 128.4)` (linear sRGB → LMS → Björn Ottosson OKLab → OKLCH)
   - Copies the active format (or one-shot CLI override format) to Wayland clipboard via `wl-copy`.
3. **Atomic Persistent History & Favorites:**
   - Persists `history`, `favorites`, and `active_format` atomically (temp file + rename) to `$XDG_CONFIG_HOME/ogsShell/color_history.json`.
   - Deduplicates by canonical uppercase hex (re-picking moves the entry to the top of `history`) and prunes `history` to `max_history` (default `30`), while never pruning pinned `favorites`.

## Go Implementation Details

* **Source Directory:** `core/services/colorpicker/`
  * `types.go`: Domain structs (`ColorEntry`, `ColorPickerState`, `ColorPickerConfig`, `ColorPickedPayload`, `PickColorPayload`, etc.).
  * `convert.go`: Pure-Go sRGB → HEX/RGB/HSL/OKLCH conversion and formatting helpers.
  * `storage.go`: Atomic disk persistence for `$XDG_CONFIG_HOME/ogsShell/color_history.json` and `config.json` `color_picker` settings reader.
  * `manager.go`: `ColorPickerManager` interface, `DefaultColorPickerManager` implementation, single-instance `hyprpicker` launcher, `wl-copy` helper, history/favorites CRUD, and state callbacks.
  * `colorpicker_test.go`: Unit tests for color conversions (including OKLCH/HSL/RGB edge cases), deduplication, history pruning, favorite pinning, and atomic storage.

### Socket Event Broadcast Schema

1. **`color_picked`** (dispatched when a color is picked via `hyprpicker` — triggers the Dynamic Island `TRANSIENT` swatch card):

```json
{
  "type": "color_picked",
  "payload": {
    "entry": {
      "id": "clr_1789400000123",
      "hex": "#A7C080",
      "rgb": "rgb(167, 192, 128)",
      "hsl": "hsl(83, 34%, 63%)",
      "oklch": "oklch(0.774 0.088 128.4)",
      "r": 167,
      "g": 192,
      "b": 128,
      "timestamp": 1789400000123,
      "favorite": false
    },
    "format": "hex",
    "copied_value": "#A7C080",
    "secondary_value": "rgb(167, 192, 128)"
  }
}
```

2. **`color_history_update`** (dispatched on pick, startup fetch, favorite toggle, delete, clear, format change, or config reload):

```json
{
  "type": "color_history_update",
  "payload": {
    "active_format": "hex",
    "lowercase_hex": false,
    "is_picking": false,
    "config": {
      "default_format": "hex",
      "lowercase_hex": false,
      "zoom_scale": 5,
      "lens_radius": 100,
      "render_inactive": true,
      "max_history": 30
    },
    "history": [],
    "favorites": []
  }
}
```

## IPC Actions

* `pick_color` (`{"format": "hex|rgb|hsl|oklch"}` optional one-shot format override)
* `get_color_history` (`{}`)
* `copy_color` (`{"hex": "#A7C080", "format": "oklch"}` or `{"value": "..."}`)
* `toggle_favorite_color` (`{"hex": "#A7C080"}`)
* `delete_color_item` (`{"hex": "#A7C080", "from_favorites": false}`)
* `clear_color_history` (`{}`)
* `set_color_format` (`{"format": "hex|rgb|hsl|oklch"}`)
* `reload_color_picker_config` (`{}`)
* `toggle_color_picker` / `open_color_picker` (`{}`)

## Related Documentation

* UI Studio & Surfaces: `[[Color-Picker-View]]`
* IPC Socket Protocol: `[[IPC-Socket-Schema]]`
* Backend Endpoints Reference: `[[Backend-Endpoints-Reference]]`
* Configuration System: `[[Configuration-System-Spec]]`
* Capture Service: `[[Capture-Service]]`
* Go Daemon Core: `[[Go-Daemon-Core]]`
