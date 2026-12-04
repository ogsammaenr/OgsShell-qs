---
title: "Control Center UI Component Suite"
type: ui-component
tags:
  - ui/control-center
  - quickshell/qml
  - apple-hig
  - dynamic-island/ui
  - system-controls
created: 2026-08-14
updated: 2026-11-22
status: active
related_notes:
  - "[[Pinned-Metrics-Widget]]"
  - "[[Connectivity-Status-Widget]]"
  - "[[Dynamic-Island-Component]]"
  - "[[Daemon-IPC-Client]]"
  - "[[Theme-Service]]"
  - "[[System-Architecture]]"
  - "[[Power-Overlay-Component]]"
  - "[[Settings-Application-Component]]"
  - "[[Plan-Unified-Control-Center-Suite]]"
  - "[[Plan-Theme-Selector-Gallery-Redesign]]"
  - "[[Plan-Dynamic-Island-System-Metrics-Pinning]]"
  - "[[Plan-Fullscreen-Power-And-Session-Overlay]]"
  - "[[Plan-Notification-Detail-Inspection-View]]"
  - "[[Plan-Add-Network-Usage-To-System-Metrics]]"
  - "[[Plan-Fix-Settings-App-Launcher-From-Control-Center]]"
  - "[[Plan-Realtime-Reactive-Control-Center-Volume-Sync]]"
  - "[[Plan-Fix-Bluetooth-Pairing-Trust-And-UI-Interaction]]"
  - "[[Plan-Control-Center-Wired-Ethernet-Management]]"
  - "[[Plan-Wifi-Scan-Refresh-Button-Animation]]"
  - "[[Plan-Fix-Wifi-Interface-Detection-Wired-Misclassification]]"
---

# Control Center UI Component Suite

> [!NOTE]
> `shell/components/widgets/controlcenter/` is a unified, Apple macOS/iOS inspired **Control Center** application running within the Dynamic Island in EXPANDED state mode.

---

## 1. Overview & Architecture

* **Design Inspiration:** Apple macOS Sequoia & iOS 18 minimalist control center. Zero emoji clutter, pure vector Nerd Font iconography, thick rounded capsule sliders, and grouped connectivity tiles.
* **Entry Point:** Clicking the right-slot `[[Connectivity-Status-Widget]]` pill during `HOVER` mode expands the island into `expandedActiveTab = "CONTROL_CENTER"`.
* **Sub-App Router (`ControlCenterView.qml`):**
  - Hosts `ControlCenterMain.qml` alongside dedicated sub-views.
  - **Auto-Reset to Main:** Ada kapandığında (`collapse()`), görünürlük değiştiğinde (`onVisibleChanged`) veya adadan bağlantı butonuna tıklandığında otomatik `resetToMain()` çağrılarak kullanıcının her zaman ana kontrol merkezi menüsünden (`MAIN`) başlaması garanti edilir.
  - Navigating into a sub-application dynamically adapts the island geometry via smooth spring animations.

```mermaid
graph TD
    PILL["ConnectivityStatusWidget"] -->|Click| EXPAND["DynamicIsland EXPANDED"]
    EXPAND --> CC["ControlCenterView"]
    CC --> MAIN["ControlCenterMain (macOS Sequoia UI)"]
    MAIN --> W["WifiView"]
    MAIN --> B["BluetoothView"]
    MAIN --> N["NotificationsView"]
    MAIN --> C["ClipboardView"]
    MAIN --> K["KeyboardLayoutView"]
    MAIN --> T["ThemesView (Visual Gallery)"]
    MAIN --> WT["WeatherView (Hourly/7-Day/Cities)"]
    MAIN -->|Power Button Click| PWR["PowerOverlay (Fullscreen Glass Modal)"]
    MAIN --> G["GameMode Instant Toggle"]
```

---

## 2. Component Modules

1. **Shared Apple HIG Primitives (`views/`):**
   * **`CCViewHeader.qml`:** Tüm alt görünümlerde ortak kullanılan dairesel geri butonu (`󰅁`), `Style.fontDisplay` / `Style.fontText` başlık-alt başlık hiyerarşisi ve sağ aksiyon slotu.
   * **`CCSegmentedControl.qml`:** `[[Apple-HIG-Minimal-Design-System]]` standardına uygun, tek parçalı yarı saydam ray üzerinde `SpringAnimation` (`spring: 28.0`, `damping: 0.78`, `epsilon: 0.01`) ile kayan seçim kapsülü (`WifiView` ve `AudioMixerView`).

2. **Modular User-Configurable Grid Engine (`ControlCenterMain.qml`, `ControlCenterTile.qml`, `ControlCenterCatalog.js`):**
   * **Config-Driven Grid Layout (`config.json` -> `control_center`):** Kontrol Merkezi artık sabit bir yerleşim yerine kullanıcının `[[Settings-Application-Component]]` içindeki **Kontrol Merkezi Grid Stüdyosu** (`ControlCenterPage.qml`) üzerinden sürükle-bırak ve köşeden boyutlandırma ile özelleştirebildiği dinamik bir ızgara motorudur (`4–8 sütun × 2–6 satır`).
   * **Dinamik Ada Boyutlandırması:** `ControlCenterView.qml`, `ControlCenterCatalog.computeGridPixelSize()` ile aktif yerleşimin gerçek genişlik ve yüksekliğini hesaplar; `DynamicIsland.qml` `SpringAnimation` (`spring: 28.0`, `damping: 0.78`, `epsilon: 0.01`) ile çentiği 0ms hot-reload eşliğinde yeniden boyutlandırır.
   * **3 Görsel Stil (`style`):**
     * `glass`: Buzlu cam bento kartları.
     * `pill`: visionOS tarzı yumuşak kapsüller ve radial telemetri halkaları.
     * `swiss`: İç içe kart olmadan tek parça OLED tuval, `1px` hairline çizgiler ve hassas kaydırıcı izi.
   * **5 Hazır Şablon (`PRESETS`):** `Bento Cockpit`, `Compact Pro`, `Spatial Horizon`, `Swiss Grid`, `Liquid Pill`.
   * **25 Boyuta Duyarlı (Responsive) Bileşen (`ControlCenterTile.qml`):**
     * `connectivity_duo`, `wifi`, `bluetooth`: Ayrık anlık donanım aç/kapat düğmesi + alt görünüm açma.
     * `brightness`, `volume`, `mic` & `night_light`: `h > w` olduğunda otomatik **iOS dikey sütun sürgü**, `w >= h` olduğunda **yatay kapsül / Swiss hassas sürgü**. `volume` (`defaultAudioSink`) ve `mic` (`defaultAudioSource`) canlı `Quickshell.Services.Pipewire` (`PwObjectTracker`) ile 0ms senkronize çalışır; `mic` ve `night_light` (`NightLightService` + `hyprsunset`, `2000K–6500K`) `1×1` modda anlık aç/kapat tuşudur, büyütülünce renk sıcaklığı/giriş sürgüsüne dönüşür.
     * `telemetry`: Yatay şerit, dikey çubuk kulesi (`h >= 2 && w <= 2`) veya dairesel Canvas radial halkaları (`pill` / geniş kart); tıklandığında `[[Pinned-Metrics-Widget]]` ile senkronize sabitlenir.
     * `media` (canlı MPRIS albüm kapağı tam arka plan + `FastBlur` + tema uyumlu gradyan perde + keskin mini kapak görseli + oynatma/ilerleme çubuğu), `capture` (SS), `ocr` (OCR metin tanıma), `record` (canlı süreli ekran kaydı), `capture_suite` (SS + OCR + Kayıt birleşik 3'lü araç), `currency` (canlı USD/EUR/BTC kurları & tıkla yenile), `weather` (`[[Weather-Service]]` canlı sıcaklık/durum/şehir kartı & tıkla `[[Weather-View]]` aç), `focus`, `notifications`, `theme`, `clipboard`, `mixer`, `gamemode`, `keyboard`, `settings`, `power`, `edit_layout`.
   * **Hızlı Stüdyo Kısayolu (`show_edit_button`):** Kontrol Merkezi üzerine gelindiğinde sağ üstte beliren `󰏫` butonu doğrudan `Settings App -> Kontrol Merkezi` sayfasını açar.

3. **Sub-Application Views (`views/`):**
   - **`ThemesView.qml` (Split Studio Görünüm & Adaptör Yöneticisi):**
     - Sol sütunda 7 temanın tamamını kaydırmasız sunan çift tonlu dairesel swatch (`bg` + `accent`) listesi; sağ sütunda normal dikey mouse tekerleği ile kaydırılabilen **2 sütunlu geniş duvar kağıdı galerisi** (aynı anda 6 önizleme, hover/aktif dosya adı scrim'i ve aktif `󰄬` rozeti).
     - Üst çubukta aktif temanın 5 renkli palet hapı, `󰒟 Sıradaki` duvar kağıdı geçiş butonu ve Go daemon'un `enabledThemeAdapters` (`Hyprland`, `Kitty`, `Zed`, `Vesktop`, `Neovim`, `GTK 3/4`, `Qt/Dolphin`, `Tmux`, `Starship`, `Btop`, `IntelliJ`, `Android Studio`) senkronizasyon anahtarlarını açıp kapatan `󰏖` çekmece görünümü.
   - **`WifiView.qml` (Ağ ve Bağlantı Yöneticisi):**
     - `CCSegmentedControl` ile kayan `[ 󰈀 Kablolu | 󰤨 Wi-Fi ]` sekme geçişi ve kenarlıksız tek parça liste yüzeyi.
     - **Kablolu (Ethernet) Yönetimi:** `nmcli` entegrasyonu ile fiziksel ethernet adaptörleri, IP/Geçit telemetrisi ve canlı Bağlan/Kes kontrolü.
     - **Kablosuz (Wi-Fi) Yönetimi:** Taranan Wi-Fi ağları, şifreli ağlar için kilit göstergesi (`󰌾`) ve satır içi parola girişi, dönen `󰑐` tarama animasyonu.
   - **`BluetoothView.qml`:** Saf monokrom Nerd Font cihaz ikonları (`󰋋`, `󰌌`, `󰍽`, `󰏲`, `󰂯`), Apple tarzı yay animasyonlu güç anahtarı ve dönen `󰑐` tarama butonu.
   - **`NotificationsView.qml`:** Sıfır emoji, uygulama bazlı vektör ikonlar, okunmamış bildirimler için minimal nokta göstergesi, DND kapsülü ve tek parça detay okuma sayfası.
   - **`ClipboardView.qml`:** Vektör sabitleme ikonları (`󰐃`/`󰐄`), sade liste satırları ve başlıkta hızlı kopyalama aksiyonlu tam metin önizleme sayfası.
   - **`KeyboardLayoutView.qml`:** `CCViewHeader` ile birleştirilmiş düzen listesi ve hızlı `󰑐 Sonraki` geçiş kapsülü.
   - **`AudioMixerView.qml` & `VolumeCapsuleSlider.qml`:** `CCSegmentedControl` sekme çubuğu, uygulama/çıkış aygıtı ses kapsülleri ve `%150` over-amplification desteği.
   - **`WeatherView.qml`:** `[[Weather-View]]` — Open-Meteo verileriyle çalışan saatlik (24s + sıcaklık eğrisi), 7 günlük (orantılı sıcaklık barları), 3×2 detay kartları ve geocoding şehir yöneticisi alt uygulaması (`530×412`).
   - **`PowerOverlay.qml`:** Bağımsız tam ekran oturum ve güç katmanı (`[[Power-Overlay-Component]]`).

---

## 3. Related Links

* Connectivity Pill: `[[Connectivity-Status-Widget]]`
* Dynamic Island: `[[Dynamic-Island-Component]]`
* Power Overlay: `[[Power-Overlay-Component]]`
* Daemon IPC: `[[Daemon-IPC-Client]]`
* Theme Service: `[[Theme-Service]]`
