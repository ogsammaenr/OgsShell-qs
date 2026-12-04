---
title: "Native Wayland Lock Screen Component"
type: ui-component
tags:
  - quickshell/qml
  - wayland/session-lock
  - security/pam
  - dynamic-island
  - dynamic-notch
  - ui/lockscreen
status: active
---

# Native Wayland Lock Screen Component

`ogsShell-qs` için `hyprlock` yerine geçen, Wayland `ext-session-lock-v1` (`WlSessionLock`) protokolü ve yerel Linux PAM (`Quickshell.Services.Pam.PamContext`) doğrulamasıyla çalışan sıfır gecikmeli kilit ekranı mimarisi.

> [!NOTE]
> Kilit ekranı `[[Shell-Root-PanelWindow]]` içine gömülü `WlSessionLock` üzerinden çalışır; kilitli değilken sıfır pencere/yüzey oluşturur (`0 MB` ek bellek), kilitlendiğinde ise tüm bağlı monitörleri eşzamanlı ve güvenli biçimde örter.

---

## 1. Dosya Konumları ve Bileşen Yapısı

* **Durum & PAM Servisi (Singleton):** `shell/backend/LockScreenService.qml` (`shell/qmldir` içinde `singleton LockScreenService 1.0`)
* **Ana Kilit Yüzeyi:** `shell/components/lockscreen/LockScreenSurface.qml`
* **Üst Notch / Island Parola Merkezi:** `shell/components/lockscreen/LockScreenAuthNotch.qml`
* **Kök Bağlantı:** `shell/shell.qml` (`WlSessionLock` + `WlSessionLockSurface`)
* **Tetikleyiciler:**
  * Hyprland Kısayolu: `SUPER + SHIFT + L` (`~/.config/hypr/lua/core/apps.lua` -> `apps.lock` & `~/.config/hypr/lua/core/keybinds.lua` -> `~/.config/ogsShell/ogsshell.sh lock`)
  * CLI: `ogsshell lock` / `ogsshell lockscreen` (`scripts/ogsshell.sh` `cmd_lock` $\to$ `open_app {"app": "lock"}`; ogsShell aktif değilse güvenlik yedeği olarak `hyprlock` çalıştırır)
  * Komut Paleti: `[[Bottom-Command-Notch]]` üzerinden `:lock` komutu

---

## 2. Canlı Bulanık Ekran Görüntüsü Arka Planı (Pre-Lock Capture Pipeline)

Kilit talebi (`LockScreenService.lock()`) geldiğinde `WlSessionLock.locked = true` yapılmadan hemen önce:

1. Açık olan geçici katmanlar (`PowerService`, `BottomNotchService`, `SnippingService`, `WindowInspectorService`) kapatılır.
2. Bağlı her monitör için paralel olarak `grim -l 0 -o <output> /tmp/ogs_lock_<output>.png` çalıştırılır (~40-80ms).
3. Yakalama tamamlandığında (veya en geç 800ms güvenlik zaman aşımında) `WlSessionLock.locked = true` tetiklenir.
4. `LockScreenSurface.qml` her monitörün kendi yakalanan karesini GPU hızlandırmalı `FastBlur` (`Config.lockscreenBlurRadius`) ve koyu karartma katmanı (`Config.lockscreenDimOpacity`) ile işler.
5. Kilit açıldığında (`unlock()`), gizlilik ve bellek temizliği amacıyla geçici `/tmp/ogs_lock_*.png` dosyaları silinir ve görüntü kaynakları boşaltılır.

---

## 3. Üst Notch / Island Morfoloji Durum Makinesi

Üst parola merkezi aktif `Config.formFactor` (`"notch"` veya `"island"`) değerine ve `[[Dynamic-Island-Component]]` yüksekliğine birebir uyum sağlar; tüm boyut ve giriş geçişlerinde yumuşak `Easing.OutQuart` / `Easing.OutCubic` (`300-360ms`) eğrilerini kullanır:

```mermaid
stateDiagram-v2
    [*] --> LOCKED_IDLE: LockScreenService.lock()
    LOCKED_IDLE --> LOCKED_TYPING: Herhangi bir tuş / Tıklama
    LOCKED_TYPING --> AUTHENTICATING: Enter / Gönder Butonu
    AUTHENTICATING --> [*]: PAM Success (unlock)
    AUTHENTICATING --> LOCKED_TYPING: PAM Failed (Yumuşak Shake)
    LOCKED_TYPING --> LOCKED_IDLE: Escape veya Parola Temizlendi
```

* **`LOCKED_IDLE`:** Yalnızca üzerinde kilit simgesi (`󰌾`) bulunan kompakt `#000000` saf OLED siyah çentik/ada (`96×28px`, aktif `notch.idle_height` / `island.idle_height` ile eşleşir). Görünmez odak hazır bekler; kullanıcının tıklamasına gerek kalmaz.
* **`LOCKED_TYPING`:** İlk karakter basıldığı anda kompakt bir giriş kapsülüne (`148×42px` başlangıç) açılır ve **yazılan her karakterle birlikte dinamik olarak genişler** (karakter başına `+13px`, üst sınır `440px`; silindikçe akıcı biçimde daralır). Simetrik `24×24px` sol/sağ yuvalar sayesinde ince **`5×5px` yumuşak haleli vektörel noktalar** daima çentiğin tam merkezinde durur; `440px` üst sınırını aşan çok uzun parolalarda nokta şeridi taşmadan sola kayar.
* **`AUTHENTICATING`:** `PamContext` (`config: "login"`) üzerinden asenkron doğrulama yapılır. Hatalı girişte yumuşak yatay sarsılma ve geçici kırmızı ikon vurgusu gösterilip parola alanı hızla yeniden yazmaya hazır hale gelir.

---

## 4. Konfigürasyon Şeması (`config.json` -> `lockscreen`)

```json
"lockscreen": {
  "blur_radius": 64,
  "dim_opacity": 0.46,
  "clock_font": "SF Pro Rounded",
  "clock_weight": "SemiBold",
  "date_font": "SF Pro Text",
  "clock_size": 196,
  "date_size": 18,
  "show_weather": true,
  "weather_style": "detailed",
  "show_media": true,
  "show_power": true,
  "pam_config": "login"
}
```

* **Tarih Altı Hava Durumu Kapsülü (`show_weather` & `weather_style`):** Aktif olduğunda ve `[[Weather-Service]]` üzerinden geçerli veri mevcutsa, `dateLabel` bileşeninin hemen altında ince, yarı saydam bir kapsül gösterilir. `weather_style: "compact"` yalnızca ikon ve sıcaklığı (`󰖕 21°`), `"detailed"` ise durum ve şehir adını (`󰖕 21° · Parçalı Bulutlu · İzmir`) ekler; `[[Settings-Application-Component]]` (`LockScreenPage.qml`) üzerinden canlı önizleme ile yönetilebilir.

---

## 5. İlgili Dokümantasyon ve Bağlantılar

* Kök Pencere Katmanı: `[[Shell-Root-PanelWindow]]`
* Dinamik Ada Bileşeni: `[[Dynamic-Island-Component]]`
* Dynamic Notch Tasarım Şartnamesi: `[[Dynamic-Notch-Design-Specification]]`
* Ters Alt Çentik: `[[Bottom-Command-Notch]]`
* Güç Menüsü: `[[Power-Overlay-Component]]`
* Keyring Güvenlik Modalı: `[[Keyring-Prompt-Modal]]`
* Konfigürasyon Sistemi: `[[Configuration-System-Spec]]`
* Tasarım Token'ları: `[[Style-Design-Tokens]]`
* Hava Durumu Servisi & Arayüzü: `[[Weather-Service]]`, `[[Weather-View]]`
* IPC İstemcisi: `[[Daemon-IPC-Client]]`
