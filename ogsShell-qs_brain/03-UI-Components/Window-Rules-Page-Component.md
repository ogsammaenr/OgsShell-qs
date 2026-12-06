---
title: "Hyprland Window Rules Page & Editor Component"
type: ui-component
tags:
  - ui/settings
  - hyprland/rules
  - hyprland/lua
  - quickshell/qml
status: active
---

# Hyprland Window Rules Page & Editor (`WindowRulesPage.qml` & `WindowRuleEditor.qml`)

> [!NOTE]
> `[[Settings-Application-Component]]` içindeki **Hyprland** sol menü grubunda yer alan, Hyprland 0.57.2'nin yerel Lua pencere kurallarını (`hl.window_rule`) görsel olarak yöneten kural listesi ve tam genişlikli kural düzenleyici bileşenleridir.

---

## 1. Dosya Konumları

* **Sayfa (Liste & Şablonlar):** `settings_app/pages/WindowRulesPage.qml`
* **Düzenleyici Bileşeni:** `settings_app/components/WindowRuleEditor.qml`
* **Backend Servisi:** `[[Hyprland-Profile-Service]]` (`core/services/hyprland/rules_types.go`, `rules_manager.go`)
* **Kalıcı Veri & Çıktı:** `~/.config/ogsShell/window_rules.json` $\to$ `~/.config/hypr/lua/generated_window_rules.lua`

---

## 2. Arayüz Mimarisi (Liste $\leftrightarrow$ Tam Genişlik Düzenleyici)

1. **Liste Görünümü (`WindowRulesPage.qml`):**
   * **Manuel Uygulama Çubuğu:** `[[Configuration-System-Spec]]` üzerindeki `settings_app.window_rules_apply_mode` değeri `"manual"` olduğunda ve uygulanmamış değişiklik varsa (`pending_apply: true`) üstte **"Hyprland'e Uygula"** aksiyon çubuğu belirir.
   * **Arama, Durum Filtresi ve Şablon Galerisi:** Kural adı, `class` veya `title` üzerinden anlık arama; `Tümü / Aktif / Pasif` filtreleri; tek tıkla başlatılabilen 5 hazır şablon (*Picture-in-Picture*, *Yüzer Diyalog*, *Şeffaf Pencere*, *Oyun/Performans*, *Çalışma Alanına Sabitle*).
   * **Sıralanabilir Kural Kartları:** Hyprland'in yukarıdan aşağı kural değerlendirme sırasını yansıtan `#1, #2...` rozetleri, Yukarı/Aşağı öncelik butonları, eşleşme rozetleri, aktif efekt hapları, Kopyala/Düzenle/Sil düğmeleri ve `Anında` modda 0ms `hyprctl eval` ile çalışan aç/kapa anahtarı.
   * **Tam Lua Çıktı İnceleyici:** `generated_window_rules.lua` dosyasının güncel içeriğini daraltılabilir çekmecede gösterir.

2. **Kural Düzenleyici (`WindowRuleEditor.qml`):**
   * **Çift Pencere Seçici:**
     * *Açık Pencereden Seç:* `get_active_windows` (`hyprctl clients -j`) ile çalışan pencereleri aramalı liste olarak açar.
     * *Ekrandan Tıkla Seç:* `start_window_pick` üzerinden `[[Window-Inspector-Overlay]]` bileşenini seçim modunda açar; yakalanan pencerenin yalnızca `class` alanı otomatik dolar, `title`, `initial_class` ve `W×H` boyutu tek tıkla eklenebilir öneri hapları (chips) olarak sunulur.
   * **Akıllı Eşleşme Modu:** `Tam Eşleş` (`^(...)$`), `İçerir` ve `Regex` seçenekleriyle regex yazmadan güvenli kural tanımı.
   * **Kademeli Efektler (Progressive Disclosure):** Konum/Boyut ve Görünüm efektleri doğrudan görünür; Gelişmiş Davranışlar (`no_anim`, `animation`, `suppress_event`, `keep_aspect_ratio`, `stay_focused`, `no_focus`, `idle_inhibit`, `tile`, `fullscreen`, `maximize`), **Ham Lua Efektleri (`raw_effects`)** ve **Canlı Lua Önizleme** açılır çekmecelerde yer alır.

---

## 3. İlgili Bağlantılar

* Sistem Mimarisi: `[[System-Architecture]]`
* Konfigürasyon Şeması: `[[Configuration-System-Spec]]`
* Backend IPC Referansı: `[[Backend-Endpoints-Reference]]`
* Hyprland Servisi: `[[Hyprland-Profile-Service]]`
* Ayarlar Uygulaması: `[[Settings-Application-Component]]`
* Pencere Denetçisi: `[[Window-Inspector-Overlay]]`
* IPC İstemcisi: `[[Daemon-IPC-Client]]`
