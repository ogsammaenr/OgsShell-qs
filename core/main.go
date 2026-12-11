package main

import (
	"context"
	"encoding/json"
	"fmt"
	"ogsShell/core/ipc"
	"ogsShell/core/logger"
	"ogsShell/core/monitors"
	"ogsShell/core/services/alarm"
	"ogsShell/core/services/bluetooth"
	"ogsShell/core/services/calendar"
	"ogsShell/core/services/capture"
	"ogsShell/core/services/clipboard"
	"ogsShell/core/services/colorpicker"
	"ogsShell/core/services/currency"
	"ogsShell/core/services/hyprland"
	"ogsShell/core/services/keyring"
	"ogsShell/core/services/keyboard"
	"ogsShell/core/services/launcher"
	"ogsShell/core/services/launcher/entry"
	"ogsShell/core/services/notifications"
	"ogsShell/core/services/theme"
	"ogsShell/core/services/theme/adapters"
	"ogsShell/core/services/weather"
	"ogsShell/core/services/wifi"
	"os"
	"os/signal"
	"path/filepath"
	"syscall"
	"time"
)

type ConnectWifiPayload struct {
	SSID     string `json:"ssid"`
	Password string `json:"password,omitempty"`
	Hidden   bool   `json:"hidden,omitempty"`
}

type GetSecretsPayload struct {
	SSIDOrUUID string `json:"ssid_or_uuid"`
}

type UpdateSecretsPayload struct {
	SSIDOrUUID string `json:"ssid_or_uuid"`
	Password   string `json:"password"`
}

type SetWifiEnabledPayload struct {
	Enabled bool `json:"enabled"`
}

type GetNetworkDetailsPayload struct {
	SSIDOrUUID string `json:"ssid_or_uuid"`
}

type SetConnectionDNSPayload struct {
	SSIDOrUUID    string   `json:"ssid_or_uuid"`
	DNS           []string `json:"dns"`
	IgnoreAutoDNS bool     `json:"ignore_auto_dns"`
}

type SetConnectionIPv6Payload struct {
	SSIDOrUUID string `json:"ssid_or_uuid"`
	Disabled   bool   `json:"disabled"`
}

type CleanupDuplicatesPayload struct {
	SSID string `json:"ssid,omitempty"`
}

func main() {
	ctx, cancel := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer cancel()

	// Logger başlat
	logger.Init()
	log := logger.Module("MAIN")

	// Socket yolunu belirle (/run/user/1000/ogs_shell.sock)
	runtimeDir := os.Getenv("XDG_RUNTIME_DIR")
	if runtimeDir == "" {
		runtimeDir = os.TempDir()
	}
	socketPath := filepath.Join(runtimeDir, "ogs_shell.sock")

	// IPC Server örneği oluştur
	server := ipc.NewServer(socketPath)

	// Modüler WifiManager istemcisini başlat
	var wifiMgr wifi.WifiManager
	dbusClient, err := wifi.NewDefaultDBusWifiClient()
	if err != nil {
		log.Warn("D-Bus Wi-Fi donanımı bulunamadı (Mock istemci devreye alınıyor)", "err", err)
		wifiMgr = wifi.NewMockWifiClient()
	} else {
		defer dbusClient.Close()
		wifiMgr = dbusClient
		log.Info("D-Bus NetworkManager Wi-Fi istemcisi başarıyla bağlandı")
	}

	// Modüler BluetoothManager istemcisini başlat
	var btMgr bluetooth.BluetoothManager
	btClient, err := bluetooth.NewDefaultDBusClient()
	if err != nil {
		log.Warn("D-Bus Bluetooth donanımı bulunamadı (Mock istemci devreye alınıyor)", "err", err)
		btMgr = bluetooth.NewMockBluetoothClient()
	} else {
		defer btClient.Close()
		btMgr = btClient
		log.Info("D-Bus BlueZ Bluetooth istemcisi başarıyla bağlandı")
	}

	// Kalıcı AlarmManager servisini başlat
	alarmMgr, err := alarm.NewDefaultAlarmManager()
	if err != nil {
		log.Error("Alarm servisi başlatılamadı", "err", err)
	} else {
		defer alarmMgr.Close()
		alarmMgr.SetTriggerCallback(func(a alarm.Alarm) {
			log.Info("⏰ ALARM ÇALIYOR!", "id", a.ID, "label", a.Label, "time", a.Time)
			payloadBytes, _ := json.Marshal(alarm.AlarmTriggeredPayload{
				ID:    a.ID,
				Label: a.Label,
				Time:  a.Time,
			})
			_ = server.Broadcast(ipc.Event{
				Type:    "alarm_triggered",
				Payload: payloadBytes,
			})
		})
		alarmMgr.SetUpdateCallback(func(alarms []alarm.Alarm) {
			payloadBytes, _ := json.Marshal(alarms)
			_ = server.Broadcast(ipc.Event{
				Type:    "alarms_update",
				Payload: payloadBytes,
			})
		})
		alarmMgr.Start(ctx)
		log.Info("Alarm servisi başarıyla başlatıldı")
	}

	// Kalıcı CalendarManager servisini başlat
	calendarMgr, err := calendar.NewDefaultCalendarManager()
	if err != nil {
		log.Error("Takvim servisi başlatılamadı", "err", err)
	} else {
		defer calendarMgr.Close()
		calendarMgr.SetReminderCallback(func(p calendar.CalendarReminderTriggeredPayload) {
			log.Info("📅 TAKVİM HATIRLATMASI!", "id", p.ID, "title", p.Title, "date", p.Date, "time", p.Time)
			payloadBytes, _ := json.Marshal(p)
			_ = server.Broadcast(ipc.Event{
				Type:    "calendar_reminder_triggered",
				Payload: payloadBytes,
			})
		})
		calendarMgr.SetEventsUpdateCallback(func(events []calendar.CalendarEvent) {
			payloadBytes, _ := json.Marshal(events)
			_ = server.Broadcast(ipc.Event{
				Type:    "calendar_events_update",
				Payload: payloadBytes,
			})
		})
		calendarMgr.Start(ctx)
		log.Info("Takvim ve tatil servisi başarıyla başlatıldı")
	}

	// Kalıcı NotificationManager servisini başlat
	notifMgr, err := notifications.NewDefaultNotificationManager("", "")
	if err != nil {
		log.Error("Bildirim servisi başlatılamadı", "err", err)
	} else {
		defer notifMgr.Close()
		notifMgr.SetUpdateCallback(func(notifs []notifications.Notification) {
			payloadBytes, _ := json.Marshal(notifs)
			_ = server.Broadcast(ipc.Event{
				Type:    "notifications_update",
				Payload: payloadBytes,
			})
		})
		notifMgr.SetDNDCallback(func(dnd bool) {
			payloadBytes, _ := json.Marshal(map[string]bool{"dnd_enabled": dnd})
			_ = server.Broadcast(ipc.Event{
				Type:    "dnd_update",
				Payload: payloadBytes,
			})
		})
		notifMgr.SetRulesCallback(func(rules []notifications.NotificationRule) {
			payloadBytes, _ := json.Marshal(rules)
			_ = server.Broadcast(ipc.Event{
				Type:    "notification_rules_update",
				Payload: payloadBytes,
			})
		})
		notifMgr.Start(ctx)
		log.Info("Bildirim ve DND yöneticisi başarıyla başlatıldı")
	}

	// Kalıcı ClipboardManager servisini başlat
	clipMgr, err := clipboard.NewDefaultClipboardManager("")
	if err != nil {
		log.Error("Pano servisi başlatılamadı", "err", err)
	} else {
		defer clipMgr.Close()
		clipMgr.SetUpdateCallback(func(items []clipboard.ClipboardItem) {
			payloadBytes, _ := json.Marshal(items)
			_ = server.Broadcast(ipc.Event{
				Type:    "clipboard_update",
				Payload: payloadBytes,
			})
		})
		clipMgr.SetCopiedCallback(func(item clipboard.ClipboardItem) {
			payloadBytes, _ := json.Marshal(clipboard.ClipboardItemCopiedPayload{
				ID:      item.ID,
				Preview: item.Preview,
				Type:    item.Type,
			})
			_ = server.Broadcast(ipc.Event{
				Type:    "clipboard_item_copied",
				Payload: payloadBytes,
			})
		})
		clipMgr.SetPinnedCallback(func(items []clipboard.PinnedItem) {
			payloadBytes, _ := json.Marshal(items)
			_ = server.Broadcast(ipc.Event{
				Type:    "pinned_clipboard_update",
				Payload: payloadBytes,
			})
		})
		clipMgr.Start(ctx)
		log.Info("Pano yöneticisi başarıyla başlatıldı")
	}

	// Klavye düzeni yöneticisini başlat
	kbMgr, err := keyboard.NewDefaultKeyboardManager()
	if err != nil {
		log.Error("Klavye servisi başlatılamadı", "err", err)
	} else {
		defer kbMgr.Close()
		kbMgr.SetUpdateCallback(func(state *keyboard.KeyboardState) {
			payloadBytes, _ := json.Marshal(state)
			_ = server.Broadcast(ipc.Event{
				Type:    "keyboard_layout_update",
				Payload: payloadBytes,
			})
		})
		kbMgr.SetCapsLockCallback(func(capsLock bool) {
			payloadBytes, _ := json.Marshal(map[string]interface{}{
				"caps_lock": capsLock,
			})
			_ = server.Broadcast(ipc.Event{
				Type:    "caps_lock_changed",
				Payload: payloadBytes,
			})
		})
		kbMgr.Start(ctx)
		log.Info("Klavye düzeni yöneticisi başarıyla başlatıldı")
	}

	// Sistem geneli tema yöneticisini başlat
	var wallpaperAdapter *adapters.WallpaperAdapter
	themeMgr, err := theme.NewDefaultThemeManager("", "")
	if err != nil {
		log.Error("Tema servisi başlatılamadı", "err", err)
	} else {
		defer themeMgr.Close()
		wallpaperAdapter = adapters.NewWallpaperAdapter()
		// Adaptörleri kaydet
		themeMgr.RegisterAdapters(
			adapters.NewHyprlandAdapter(),
			adapters.NewKittyAdapter(),
			adapters.NewZedAdapter(),
			adapters.NewVesktopAdapter(),
			adapters.NewNvimAdapter(),
			adapters.NewDolphinQtAdapter(),
			adapters.NewBtopAdapter(),
			adapters.NewGtkAdapter(),
			adapters.NewTmuxAdapter(),
			adapters.NewIntelliJAdapter(),
			adapters.NewAndroidStudioAdapter(),
			adapters.NewStarshipAdapter(),
			wallpaperAdapter,
		)
		themeMgr.SetUpdateCallback(func(state *theme.ThemeState) {
			payloadBytes, _ := json.Marshal(state)
			_ = server.Broadcast(ipc.Event{
				Type:    "theme_update",
				Payload: payloadBytes,
			})
		})
		themeMgr.Start(ctx)
		log.Info("Tema yöneticisi ve adaptörleri başarıyla başlatıldı")
	}

	// Uygulama Arama ve Başlatma (Launcher) servisini başlat
	launcherMgr, err := launcher.NewDefaultLauncherManager("", nil)
	if err != nil {
		log.Error("Launcher servisi başlatılamadı", "err", err)
	} else {
		defer launcherMgr.Close()
		launcherMgr.SetUpdateCallback(func(apps []entry.AppEntry) {
			payloadBytes, _ := json.Marshal(apps)
			_ = server.Broadcast(ipc.Event{
				Type:    "app_list_data",
				Payload: payloadBytes,
			})
		})
		launcherMgr.Start(ctx)
		log.Info("Launcher servisi başarıyla başlatıldı")
	}

	// Kur Çevirici (Currency) servisini başlat
	var currencyMgr currency.CurrencyManager
	cMgr, err := currency.NewDefaultCurrencyManager()
	if err != nil {
		log.Error("Kur servisi başlatılamadı", "err", err)
	} else {
		defer cMgr.Close()
		currencyMgr = cMgr
		cMgr.SetUpdateCallback(func(rates *currency.CurrencyRates) {
			payloadBytes, _ := json.Marshal(rates)
			_ = server.Broadcast(ipc.Event{
				Type:    "currency_rates_update",
				Payload: payloadBytes,
			})
		})
		cMgr.Start(ctx)
		log.Info("Kur çevirici servisi başarıyla başlatıldı")
	}

	// Hava Durumu (Weather) servisini başlat
	var weatherMgr weather.WeatherManager
	wMgr, err := weather.NewDefaultWeatherManager()
	if err != nil {
		log.Error("Hava durumu servisi başlatılamadı", "err", err)
	} else {
		defer wMgr.Close()
		weatherMgr = wMgr
		wMgr.SetUpdateCallback(func(state *weather.WeatherState) {
			payloadBytes, _ := json.Marshal(state)
			_ = server.Broadcast(ipc.Event{
				Type:    "weather_update",
				Payload: payloadBytes,
			})
		})
		wMgr.SetAlertCallback(func(alert weather.WeatherAlert) {
			if notifMgr == nil {
				return
			}
			created, shouldPopup, reason, procErr := notifMgr.ProcessIncoming(notifications.AddNotificationPayload{
				AppName: "Hava Durumu",
				Summary: alert.Summary,
				Body:    alert.Body,
				Icon:    alert.Icon,
				Urgency: alert.Urgency,
			})
			if procErr == nil && created != nil {
				respBytes, _ := json.Marshal(notifications.NotificationReceivedPayload{
					Notification: *created,
					ShouldPopup:  shouldPopup,
					Reason:       reason,
				})
				_ = server.Broadcast(ipc.Event{
					Type:    "notification_received",
					Payload: respBytes,
				})
			}
		})
		wMgr.Start(ctx)
		log.Info("Hava durumu servisi başarıyla başlatıldı")
	}

	// Renk Seçici (Color Picker / hyprpicker) servisini başlat
	var colorPickerMgr colorpicker.ColorPickerManager
	cpMgr, err := colorpicker.NewDefaultColorPickerManager()
	if err != nil {
		log.Error("Renk seçici servisi başlatılamadı", "err", err)
	} else {
		colorPickerMgr = cpMgr
		cpMgr.SetUpdateCallback(func(state colorpicker.ColorPickerState) {
			payloadBytes, _ := json.Marshal(state)
			_ = server.Broadcast(ipc.Event{
				Type:    "color_history_update",
				Payload: payloadBytes,
			})
		})
		cpMgr.SetPickedCallback(func(payload colorpicker.ColorPickedPayload) {
			payloadBytes, _ := json.Marshal(payload)
			_ = server.Broadcast(ipc.Event{
				Type:    "color_picked",
				Payload: payloadBytes,
			})
		})
		log.Info("Renk seçici servisi başarıyla başlatıldı")
	}

	// Ekran Yakalama, OCR ve Kayıt servisini başlat
	var captureMgr capture.CaptureManager
	cptMgr, err := capture.NewDefaultCaptureManager()
	if err != nil {
		log.Error("Ekran yakalama servisi başlatılamadı", "err", err)
	} else {
		defer cptMgr.Close()
		captureMgr = cptMgr
		cptMgr.SetRecordUpdateCallback(func(state capture.RecordState) {
			payloadBytes, _ := json.Marshal(state)
			_ = server.Broadcast(ipc.Event{
				Type:    "recording_state_update",
				Payload: payloadBytes,
			})
		})
		cptMgr.SetRecordFinishedCallback(func(result capture.RecordFinishedPayload) {
			payloadBytes, _ := json.Marshal(result)
			_ = server.Broadcast(ipc.Event{
				Type:    "recording_finished",
				Payload: payloadBytes,
			})
		})
		log.Info("Ekran yakalama, OCR ve kayıt servisi başarıyla başlatıldı")
	}

	// Hyprland profil ve efekt yöneticisini başlat
	hyprMgr := hyprland.NewManager()
	if themeMgr != nil {
		hyprMgr.SetThemeColorsProvider(func() (string, string) {
			st, err := themeMgr.GetState()
			if err != nil || st == nil || st.ActiveTheme == nil {
				return "", ""
			}
			return st.ActiveTheme.Colors["accent"], st.ActiveTheme.Colors["surface"]
		})
		hyprMgr.RefreshThemeBorderColors()
	}
	hyprMgr.SetOnStateChange(func(state *hyprland.HyprState) {
		payloadBytes, _ := json.Marshal(state)
		_ = server.Broadcast(ipc.Event{
			Type:    "hypr_state_update",
			Payload: payloadBytes,
		})
	})
	hyprMgr.SetOnWindowRulesChange(func(state *hyprland.WindowRulesState) {
		payloadBytes, _ := json.Marshal(state)
		_ = server.Broadcast(ipc.Event{
			Type:    "window_rules_update",
			Payload: payloadBytes,
		})
	})
	go hyprMgr.Watch(ctx)
	log.Info("Hyprland profil ve efekt yöneticisi başarıyla başlatıldı")

	// Keyring kimlik doğrulama prompter yöneticisini başlat
	keyringMgr := keyring.NewManager()
	keyringMgr.SetOnPromptRequested(func(payload keyring.PromptRequestedPayload) {
		payloadBytes, _ := json.Marshal(payload)
		_ = server.Broadcast(ipc.Event{
			Type:    "keyring_prompt_requested",
			Payload: payloadBytes,
		})
	})
	keyringMgr.SetOnPromptDismissed(func(payload keyring.PromptDismissedPayload) {
		payloadBytes, _ := json.Marshal(payload)
		_ = server.Broadcast(ipc.Event{
			Type:    "keyring_prompt_dismissed",
			Payload: payloadBytes,
		})
	})
	go keyringMgr.Watch(ctx)
	log.Info("Keyring prompter yöneticisi başarıyla başlatıldı")

	// Socket üzerinden gelecek RPC komutlarını işleyecek Handler
	server.SetActionHandler(func(action ipc.Action) error {
		switch action.Name {
		case "get_calendar_month":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.GetCalendarMonthPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			monthData := calendarMgr.GetMonthData(p.Year, p.Month)
			payloadBytes, _ := json.Marshal(monthData)
			return server.Broadcast(ipc.Event{
				Type:    "calendar_month_data",
				Payload: payloadBytes,
			})

		case "add_calendar_event":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.AddCalendarEventPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("add_calendar_event args çözülemedi: %w", err)
			}
			created, err := calendarMgr.AddEvent(calendar.CalendarEvent{
				Title:               p.Title,
				Description:         p.Description,
				Date:                p.Date,
				Time:                p.Time,
				AllDay:              p.AllDay,
				Color:               p.Color,
				NotifyBeforeMinutes: p.NotifyBeforeMinutes,
			})
			if err != nil {
				return fmt.Errorf("etkinlik eklenemedi: %w", err)
			}
			log.Info("Yeni takvim etkinliği eklendi", "id", created.ID, "title", created.Title)
			return nil

		case "update_calendar_event":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.UpdateCalendarEventPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("update_calendar_event args çözülemedi: %w", err)
			}
			_, err := calendarMgr.UpdateEvent(p)
			return err

		case "delete_calendar_event":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.DeleteCalendarEventPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_calendar_event args çözülemedi: %w", err)
			}
			return calendarMgr.DeleteEvent(p.ID)

		case "toggle_calendar_event":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.ToggleCalendarEventPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("toggle_calendar_event args çözülemedi: %w", err)
			}
			_, err := calendarMgr.ToggleEventCompleted(p.ID, p.Completed)
			return err

		case "get_holidays":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.GetHolidaysPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			holidays := calendarMgr.GetHolidays(p.Year)
			payloadBytes, _ := json.Marshal(holidays)
			return server.Broadcast(ipc.Event{
				Type:    "holidays_data",
				Payload: payloadBytes,
			})

		case "sync_holidays":
			if calendarMgr == nil {
				return fmt.Errorf("takvim servisi devrede değil")
			}
			var p calendar.GetHolidaysPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			go func(year int) {
				holidays, err := calendarMgr.SyncHolidays(ctx, year)
				if err == nil {
					payloadBytes, _ := json.Marshal(holidays)
					_ = server.Broadcast(ipc.Event{
						Type:    "holidays_data",
						Payload: payloadBytes,
					})
					now := time.Now()
					monthData := calendarMgr.GetMonthData(now.Year(), int(now.Month()))
					mDataBytes, _ := json.Marshal(monthData)
					_ = server.Broadcast(ipc.Event{
						Type:    "calendar_month_data",
						Payload: mDataBytes,
					})
				}
			}(p.Year)
			return nil
		case "add_alarm":
			if alarmMgr == nil {
				return fmt.Errorf("alarm servisi devrede değil")
			}
			var p alarm.AddAlarmPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("add_alarm args çözülemedi: %w", err)
			}
			enabled := true
			if p.Enabled != nil {
				enabled = *p.Enabled
			}
			created, err := alarmMgr.AddAlarm(alarm.Alarm{
				Time:      p.Time,
				Days:      p.Days,
				Label:     p.Label,
				Enabled:   enabled,
				SoundPath: p.SoundPath,
			})
			if err != nil {
				return fmt.Errorf("alarm eklenemedi: %w", err)
			}
			log.Info("Yeni alarm eklendi", "id", created.ID, "time", created.Time, "label", created.Label)
			return nil

		case "delete_alarm":
			if alarmMgr == nil {
				return fmt.Errorf("alarm servisi devrede değil")
			}
			var p alarm.DeleteAlarmPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_alarm args çözülemedi: %w", err)
			}
			log.Info("Alarm siliniyor", "id", p.ID)
			return alarmMgr.DeleteAlarm(p.ID)

		case "toggle_alarm":
			if alarmMgr == nil {
				return fmt.Errorf("alarm servisi devrede değil")
			}
			var p alarm.ToggleAlarmPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("toggle_alarm args çözülemedi: %w", err)
			}
			log.Info("Alarm durumu değiştiriliyor", "id", p.ID)
			_, err := alarmMgr.ToggleAlarm(p.ID, p.Enabled)
			return err

		case "snooze_alarm":
			if alarmMgr == nil {
				return fmt.Errorf("alarm servisi devrede değil")
			}
			var p alarm.SnoozeAlarmPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			log.Info("Alarm erteleniyor", "id", p.ID, "minutes", p.Minutes)
			_, err := alarmMgr.SnoozeAlarm(p.ID, p.Minutes)
			return err

		case "dismiss_alarm":
			if alarmMgr == nil {
				return fmt.Errorf("alarm servisi devrede değil")
			}
			var p alarm.DismissAlarmPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			log.Info("Alarm kapatılıyor / durduruluyor", "id", p.ID)
			return alarmMgr.DismissAlarm(p.ID)

		case "get_alarms":
			if alarmMgr == nil {
				return fmt.Errorf("alarm servisi devrede değil")
			}
			alarms := alarmMgr.GetAlarms()
			payloadBytes, _ := json.Marshal(alarms)
			return server.Broadcast(ipc.Event{
				Type:    "alarms_update",
				Payload: payloadBytes,
			})
		case "toggle_bluetooth":
			var p bluetooth.ToggleBluetoothPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			if p.Enabled != nil {
				log.Info("Bluetooth gücü ayarlanıyor", "enabled", *p.Enabled)
				return btMgr.SetPowered(ctx, *p.Enabled)
			}
			log.Info("Bluetooth gücü değiştiriliyor (toggle)")
			return btMgr.TogglePower(ctx)

		case "connect_bluetooth":
			var p bluetooth.ConnectBluetoothPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("connect_bluetooth args çözülemedi: %w", err)
			}
			log.Info("Bluetooth bağlantı isteği", "mac", p.MAC)
			return btMgr.ConnectDevice(ctx, p.MAC)

		case "disconnect_bluetooth":
			var p bluetooth.DisconnectBluetoothPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("disconnect_bluetooth args çözülemedi: %w", err)
			}
			log.Info("Bluetooth bağlantı kesme isteği", "mac", p.MAC)
			return btMgr.DisconnectDevice(ctx, p.MAC)

		case "start_bluetooth_scan":
			log.Info("Bluetooth 15s tarama başlatılıyor")
			return btMgr.StartDiscoveryWithTimeout(ctx, 15*time.Second)

		case "stop_bluetooth_scan":
			log.Info("Bluetooth tarama durduruluyor")
			return btMgr.StopDiscovery(ctx)

		case "get_bluetooth_state", "get_bluetooth_devices":
			state, err := btMgr.GetState(ctx)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "bluetooth_update",
				Payload: payloadBytes,
			})
		case "scan_wifi":
			log.Info("Wi-Fi tarama isteği alındı")
			go func() {
				_ = wifiMgr.RequestScan(ctx)
			}()
			aps, err := wifiMgr.ScanNetworks(ctx)
			if err != nil {
				return fmt.Errorf("tarama hatası: %w", err)
			}
			payloadBytes, _ := json.Marshal(aps)
			_ = server.Broadcast(ipc.Event{
				Type:    "wifi_update",
				Payload: payloadBytes,
			})
			return server.Broadcast(ipc.Event{
				Type:    "wifi_scan_results",
				Payload: payloadBytes,
			})

		case "get_saved_wifi_profiles":
			log.Info("Kayıtlı Wi-Fi profilleri isteniyor")
			profiles, err := wifiMgr.GetSavedProfiles(ctx)
			if err != nil {
				return fmt.Errorf("profiller listelenemedi: %w", err)
			}
			payloadBytes, _ := json.Marshal(profiles)
			return server.Broadcast(ipc.Event{
				Type:    "saved_wifi_profiles",
				Payload: payloadBytes,
			})

		case "get_wifi_secrets":
			var p GetSecretsPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("get_wifi_secrets args çözülemedi: %w", err)
			}
			log.Info("Wi-Fi şifre bilgisi isteniyor", "target", p.SSIDOrUUID)
			sec, err := wifiMgr.GetProfileSecrets(ctx, p.SSIDOrUUID)
			if err != nil {
				return fmt.Errorf("şifre okunamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(sec)
			return server.Broadcast(ipc.Event{
				Type:    "wifi_secrets",
				Payload: payloadBytes,
			})

		case "connect_wifi":
			var p ConnectWifiPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("connect_wifi args çözülemedi: %w", err)
			}
			log.Info("Wi-Fi bağlantı isteği tetikleniyor", "ssid", p.SSID)
			return wifiMgr.Connect(ctx, wifi.ConnectRequest{
				SSID:     p.SSID,
				Password: p.Password,
				Hidden:   p.Hidden,
			})

		case "disconnect_wifi":
			log.Info("Wi-Fi kesme isteği tetikleniyor")
			return wifiMgr.Disconnect(ctx)

		case "update_wifi_secrets":
			var p UpdateSecretsPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("update_wifi_secrets args çözülemedi: %w", err)
			}
			log.Info("Wi-Fi şifre güncelleme isteği", "target", p.SSIDOrUUID)
			return wifiMgr.UpdateProfileSecrets(ctx, p.SSIDOrUUID, p.Password)

		case "delete_wifi_profile", "forget_wifi":
			var p GetSecretsPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_wifi_profile args çözülemedi: %w", err)
			}
			log.Info("Wi-Fi profili siliniyor", "target", p.SSIDOrUUID)
			return wifiMgr.DeleteProfile(ctx, p.SSIDOrUUID)

		case "set_wifi_enabled":
			var p SetWifiEnabledPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_wifi_enabled args çözülemedi: %w", err)
			}
			log.Info("Wi-Fi gücü değiştiriliyor", "enabled", p.Enabled)
			return wifiMgr.SetWifiEnabled(ctx, p.Enabled)

		case "get_active_wifi":
			info, err := wifiMgr.GetActiveConnection(ctx)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(info)
			return server.Broadcast(ipc.Event{
				Type:    "active_wifi_info",
				Payload: payloadBytes,
			})

		case "get_network_details":
			var p GetNetworkDetailsPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			details, err := wifiMgr.GetNetworkDetails(ctx, p.SSIDOrUUID)
			if err != nil {
				return fmt.Errorf("ağ detayları okunamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(details)
			return server.Broadcast(ipc.Event{
				Type:    "network_details",
				Payload: payloadBytes,
			})

		case "get_wired_connections":
			connections, err := wifiMgr.GetWiredConnections(ctx)
			if err != nil {
				return fmt.Errorf("kablolu bağlantılar okunamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(connections)
			return server.Broadcast(ipc.Event{
				Type:    "wired_connections_update",
				Payload: payloadBytes,
			})

		case "set_connection_dns":
			var p SetConnectionDNSPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_connection_dns args çözülemedi: %w", err)
			}
			log.Info("DNS sunucuları güncelleniyor", "target", p.SSIDOrUUID, "dns", p.DNS, "ignore_auto_dns", p.IgnoreAutoDNS)
			if err := wifiMgr.SetConnectionDNS(ctx, wifi.SetConnectionDNSRequest{
				SSIDOrUUID:    p.SSIDOrUUID,
				DNS:           p.DNS,
				IgnoreAutoDNS: p.IgnoreAutoDNS,
			}); err != nil {
				return fmt.Errorf("DNS güncellenemedi: %w", err)
			}
			if details, err := wifiMgr.GetNetworkDetails(ctx, p.SSIDOrUUID); err == nil {
				pBytes, _ := json.Marshal(details)
				_ = server.Broadcast(ipc.Event{
					Type:    "network_details",
					Payload: pBytes,
				})
			}
			if wiredConns, err := wifiMgr.GetWiredConnections(ctx); err == nil {
				wBytes, _ := json.Marshal(wiredConns)
				_ = server.Broadcast(ipc.Event{
					Type:    "wired_connections_update",
					Payload: wBytes,
				})
			}
			return nil

		case "set_connection_ipv6":
			var p SetConnectionIPv6Payload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_connection_ipv6 args çözülemedi: %w", err)
			}
			log.Info("IPv6 durumu güncelleniyor", "target", p.SSIDOrUUID, "disabled", p.Disabled)
			if err := wifiMgr.SetConnectionIPv6(ctx, wifi.SetConnectionIPv6Request{
				SSIDOrUUID: p.SSIDOrUUID,
				Disabled:   p.Disabled,
			}); err != nil {
				return fmt.Errorf("IPv6 güncellenemedi: %w", err)
			}
			if details, err := wifiMgr.GetNetworkDetails(ctx, p.SSIDOrUUID); err == nil {
				pBytes, _ := json.Marshal(details)
				_ = server.Broadcast(ipc.Event{
					Type:    "network_details",
					Payload: pBytes,
				})
			}
			if wiredConns, err := wifiMgr.GetWiredConnections(ctx); err == nil {
				wBytes, _ := json.Marshal(wiredConns)
				_ = server.Broadcast(ipc.Event{
					Type:    "wired_connections_update",
					Payload: wBytes,
				})
			}
			return nil

		case "cleanup_duplicate_profiles":
			var p CleanupDuplicatesPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			log.Info("Kopya Wi-Fi profilleri temizleniyor", "filter_ssid", p.SSID)
			res, err := wifiMgr.CleanupDuplicateProfiles(ctx, p.SSID)
			if err != nil {
				return fmt.Errorf("kopya profiller temizlenemedi: %w", err)
			}
			payloadBytes, _ := json.Marshal(res)
			_ = server.Broadcast(ipc.Event{
				Type:    "cleanup_duplicates_result",
				Payload: payloadBytes,
			})
			if profiles, err := wifiMgr.GetSavedProfiles(ctx); err == nil {
				pBytes, _ := json.Marshal(profiles)
				_ = server.Broadcast(ipc.Event{
					Type:    "saved_wifi_profiles",
					Payload: pBytes,
				})
			}
			return nil

		case "add_notification":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			var p notifications.AddNotificationPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("add_notification args çözülemedi: %w", err)
			}
			created, shouldPopup, reason, err := notifMgr.ProcessIncoming(p)
			if err != nil {
				return fmt.Errorf("bildirim işlenemedi: %w", err)
			}
			if created != nil {
				respBytes, _ := json.Marshal(notifications.NotificationReceivedPayload{
					Notification: *created,
					ShouldPopup:  shouldPopup,
					Reason:       reason,
				})
				return server.Broadcast(ipc.Event{
					Type:    "notification_received",
					Payload: respBytes,
				})
			}
			return nil

		case "get_notifications":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			notifs := notifMgr.GetNotifications()
			payloadBytes, _ := json.Marshal(notifs)
			return server.Broadcast(ipc.Event{
				Type:    "notifications_update",
				Payload: payloadBytes,
			})

		case "delete_notification":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			var p notifications.DeleteNotificationPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_notification args çözülemedi: %w", err)
			}
			return notifMgr.DeleteNotification(p.ID)

		case "clear_notifications":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			return notifMgr.ClearAll()

		case "mark_notification_read":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			var p notifications.MarkReadPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			if p.All || p.ID == "" {
				return notifMgr.MarkAllAsRead()
			}
			return notifMgr.MarkAsRead(p.ID)

		case "toggle_dnd":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			var p notifications.ToggleDNDPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			dnd := notifMgr.ToggleDND(p.Enabled)
			payloadBytes, _ := json.Marshal(map[string]bool{"dnd_enabled": dnd})
			return server.Broadcast(ipc.Event{
				Type:    "dnd_update",
				Payload: payloadBytes,
			})

		case "get_dnd_state":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			dnd := notifMgr.IsDND()
			payloadBytes, _ := json.Marshal(map[string]bool{"dnd_enabled": dnd})
			return server.Broadcast(ipc.Event{
				Type:    "dnd_update",
				Payload: payloadBytes,
			})

		case "set_notification_rule":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			var p notifications.SetRulePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_notification_rule args çözülemedi: %w", err)
			}
			sound := false
			if p.SoundEnabled != nil {
				sound = *p.SoundEnabled
			}
			return notifMgr.SetRule(notifications.NotificationRule{
				AppName:      p.AppName,
				Mode:         p.Mode,
				SoundEnabled: sound,
			})

		case "delete_notification_rule":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			var p notifications.DeleteRulePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_notification_rule args çözülemedi: %w", err)
			}
			return notifMgr.DeleteRule(p.AppName)

		case "get_notification_rules":
			if notifMgr == nil {
				return fmt.Errorf("bildirim servisi devrede değil")
			}
			rules := notifMgr.GetRules()
			payloadBytes, _ := json.Marshal(rules)
			return server.Broadcast(ipc.Event{
				Type:    "notification_rules_update",
				Payload: payloadBytes,
			})

		case "get_clipboard_history":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			var p clipboard.GetHistoryPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			items, err := clipMgr.GetHistory(p.Limit, p.Query)
			if err != nil {
				return fmt.Errorf("pano geçmişi alınamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(items)
			return server.Broadcast(ipc.Event{
				Type:    "clipboard_update",
				Payload: payloadBytes,
			})

		case "copy_clipboard_item":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			var p clipboard.CopyItemPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("copy_clipboard_item args çözülemedi: %w", err)
			}
			return clipMgr.CopyItem(p.ID, p.Text)

		case "get_clipboard_content":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			var p clipboard.GetItemContentPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("get_clipboard_content args çözülemedi: %w", err)
			}
			content, err := clipMgr.GetItemContent(p.ID)
			if err != nil {
				return fmt.Errorf("pano içeriği çözülemedi: %w", err)
			}
			payloadBytes, _ := json.Marshal(clipboard.ItemContentResponse{
				ID:      p.ID,
				Content: content,
				Type:    "text",
			})
			return server.Broadcast(ipc.Event{
				Type:    "clipboard_content_data",
				Payload: payloadBytes,
			})

		case "delete_clipboard_item":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			var p clipboard.DeleteItemPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_clipboard_item args çözülemedi: %w", err)
			}
			return clipMgr.DeleteItem(p.ID)

		case "clear_clipboard_history":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			return clipMgr.ClearHistory()

		case "pin_clipboard_item":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			var p clipboard.PinItemPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("pin_clipboard_item args çözülemedi: %w", err)
			}
			_, err := clipMgr.PinItem(p.ID, p.Text, p.Label)
			return err

		case "unpin_clipboard_item":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			var p clipboard.UnpinItemPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("unpin_clipboard_item args çözülemedi: %w", err)
			}
			return clipMgr.UnpinItem(p.ID)

		case "get_pinned_clipboard_items":
			if clipMgr == nil {
				return fmt.Errorf("pano servisi devrede değil")
			}
			pinned := clipMgr.GetPinned()
			payloadBytes, _ := json.Marshal(pinned)
			return server.Broadcast(ipc.Event{
				Type:    "pinned_clipboard_update",
				Payload: payloadBytes,
			})

		case "get_keyboard_layout":
			if kbMgr == nil {
				return fmt.Errorf("klavye servisi devrede değil")
			}
			state, err := kbMgr.GetState()
			if err != nil {
				return fmt.Errorf("klavye durumu alınamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "keyboard_layout_update",
				Payload: payloadBytes,
			})

		case "switch_keyboard_layout":
			if kbMgr == nil {
				return fmt.Errorf("klavye servisi devrede değil")
			}
			var p keyboard.SwitchLayoutPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			state, err := kbMgr.SwitchLayout(p.Target, p.Device)
			if err != nil {
				return fmt.Errorf("klavye düzeni değiştirilemedi: %w", err)
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "keyboard_layout_update",
				Payload: payloadBytes,
			})

		case "set_configured_layouts":
			if kbMgr == nil {
				return fmt.Errorf("klavye servisi devrede değil")
			}
			var p keyboard.SetConfiguredLayoutsPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_configured_layouts args çözülemedi: %w", err)
			}
			state, err := kbMgr.SetConfiguredLayouts(p.Layouts, p.Variants)
			if err != nil {
				return fmt.Errorf("klavye düzenleri ayarlanamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "keyboard_layout_update",
				Payload: payloadBytes,
			})

		case "get_available_system_layouts":
			if kbMgr == nil {
				return fmt.Errorf("klavye servisi devrede değil")
			}
			available := kbMgr.GetAvailableLayouts()
			payloadBytes, _ := json.Marshal(available)
			return server.Broadcast(ipc.Event{
				Type:    "available_layouts_data",
				Payload: payloadBytes,
			})

		case "get_theme_state":
			if themeMgr == nil {
				return fmt.Errorf("tema servisi devrede değil")
			}
			state, err := themeMgr.GetState()
			if err != nil {
				return fmt.Errorf("tema durumu alınamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "theme_update",
				Payload: payloadBytes,
			})

		case "get_available_themes":
			if themeMgr == nil {
				return fmt.Errorf("tema servisi devrede değil")
			}
			themes := themeMgr.GetAvailableThemes()
			payloadBytes, _ := json.Marshal(themes)
			return server.Broadcast(ipc.Event{
				Type:    "available_themes_data",
				Payload: payloadBytes,
			})

		case "set_active_theme":
			if themeMgr == nil {
				return fmt.Errorf("tema servisi devrede değil")
			}
			var p theme.SetThemePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_active_theme args çözülemedi: %w", err)
			}
			_, err := themeMgr.SetActiveTheme(p.ThemeID)
			if err == nil && hyprMgr != nil {
				hyprMgr.RefreshThemeBorderColors()
			}
			return err

		case "save_custom_theme":
			return fmt.Errorf("özel tema ekleme devre dışı; temalar shared/themes/themes.json ile yönetilmektedir")

		case "delete_custom_theme":
			return fmt.Errorf("özel tema silme devre dışı; temalar shared/themes/themes.json ile yönetilmektedir")

		case "toggle_theme_adapter":
			if themeMgr == nil {
				return fmt.Errorf("tema servisi devrede değil")
			}
			var p theme.ToggleAdapterPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("toggle_theme_adapter args çözülemedi: %w", err)
			}
			return themeMgr.ToggleAdapter(p.AdapterID, p.Enabled)

		case "get_theme_wallpapers":
			if wallpaperAdapter == nil {
				return fmt.Errorf("wallpaper adaptörü devrede değil")
			}
			var p theme.GetThemeWallpapersPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			themeID := p.ThemeID
			if themeID == "" && themeMgr != nil {
				state, _ := themeMgr.GetState()
				if state != nil && state.ActiveTheme != nil {
					themeID = state.ActiveTheme.ID
				}
			}
			if themeID == "" {
				themeID = "everforest"
			}
			wallpapers, active, err := wallpaperAdapter.GetThemeWallpapers(themeID)
			if err != nil {
				return fmt.Errorf("duvar kağıtları alınamadı: %w", err)
			}
			payloadBytes, _ := json.Marshal(theme.ThemeWallpapersResponse{
				ThemeID:         themeID,
				ActiveWallpaper: active,
				Wallpapers:      wallpapers,
			})
			return server.Broadcast(ipc.Event{
				Type:    "theme_wallpapers_data",
				Payload: payloadBytes,
			})

		case "set_wallpaper":
			if wallpaperAdapter == nil {
				return fmt.Errorf("wallpaper adaptörü devrede değil")
			}
			var p theme.SetWallpaperPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_wallpaper args çözülemedi: %w", err)
			}
			if p.ThemeID == "" && themeMgr != nil {
				state, _ := themeMgr.GetState()
				if state != nil && state.ActiveTheme != nil {
					p.ThemeID = state.ActiveTheme.ID
				}
			}
			if err := wallpaperAdapter.SetSpecificWallpaper(p.ThemeID, p.WallpaperPath); err != nil {
				return err
			}
			wallpapers, active, _ := wallpaperAdapter.GetThemeWallpapers(p.ThemeID)
			payloadBytes, _ := json.Marshal(theme.ThemeWallpapersResponse{
				ThemeID:         p.ThemeID,
				ActiveWallpaper: active,
				Wallpapers:      wallpapers,
			})
			return server.Broadcast(ipc.Event{
				Type:    "theme_wallpapers_data",
				Payload: payloadBytes,
			})

		case "next_wallpaper":
			if wallpaperAdapter == nil {
				return fmt.Errorf("wallpaper adaptörü devrede değil")
			}
			var p theme.NextWallpaperPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			themeID := p.ThemeID
			if themeID == "" && themeMgr != nil {
				state, _ := themeMgr.GetState()
				if state != nil && state.ActiveTheme != nil {
					themeID = state.ActiveTheme.ID
				}
			}
			if themeID == "" {
				themeID = "everforest"
			}
			nextPath, err := wallpaperAdapter.NextWallpaper(themeID)
			if err != nil {
				return err
			}
			wallpapers, _, _ := wallpaperAdapter.GetThemeWallpapers(themeID)
			payloadBytes, _ := json.Marshal(theme.ThemeWallpapersResponse{
				ThemeID:         themeID,
				ActiveWallpaper: nextPath,
				Wallpapers:      wallpapers,
			})
			return server.Broadcast(ipc.Event{
				Type:    "theme_wallpapers_data",
				Payload: payloadBytes,
			})

		case "search_apps":
			if launcherMgr == nil {
				return fmt.Errorf("launcher servisi devrede değil")
			}
			var p entry.SearchQueryPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			results := launcherMgr.Search(p.Query, p.Limit)
			respPayload := entry.AppSearchResultPayload{
				Query:   p.Query,
				Results: results,
				Total:   len(results),
			}
			payloadBytes, _ := json.Marshal(respPayload)
			return server.Broadcast(ipc.Event{
				Type:    "app_search_results",
				Payload: payloadBytes,
			})

		case "list_apps":
			if launcherMgr == nil {
				return fmt.Errorf("launcher servisi devrede değil")
			}
			var p entry.ListAppsPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			apps := launcherMgr.List(p.Limit)
			payloadBytes, _ := json.Marshal(apps)
			return server.Broadcast(ipc.Event{
				Type:    "app_list_data",
				Payload: payloadBytes,
			})

		case "launch_app":
			if launcherMgr == nil {
				return fmt.Errorf("launcher servisi devrede değil")
			}
			var p entry.LaunchAppPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("launch_app args çözülemedi: %w", err)
			}
			err := launcherMgr.Launch(p.ID, p.Exec)
			launchResult := entry.AppLaunchedPayload{
				ID:      p.ID,
				Success: err == nil,
			}
			if err != nil {
				launchResult.Error = err.Error()
			} else if app, ok := launcherMgr.GetAppByID(p.ID); ok {
				launchResult.Name = app.Name
			}
			payloadBytes, _ := json.Marshal(launchResult)
			_ = server.Broadcast(ipc.Event{
				Type:    "app_launched",
				Payload: payloadBytes,
			})
			return err

		case "reindex_apps":
			if launcherMgr == nil {
				return fmt.Errorf("launcher servisi devrede değil")
			}
			launcherMgr.Reindex()
			apps := launcherMgr.List(0)
			payloadBytes, _ := json.Marshal(apps)
			return server.Broadcast(ipc.Event{
				Type:    "app_list_data",
				Payload: payloadBytes,
			})

		case "toggle_launcher":
			log.Info("Uygulama başlatıcı tetiklendi (toggle_launcher)")
			return server.Broadcast(ipc.Event{
				Type:    "toggle_launcher",
				Payload: []byte("{}"),
			})

		case "open_launcher":
			log.Info("Uygulama başlatıcı açılıyor (open_launcher)")
			return server.Broadcast(ipc.Event{
				Type:    "open_launcher",
				Payload: []byte("{}"),
			})

		case "close_launcher":
			log.Info("Uygulama başlatıcı kapatılıyor (close_launcher)")
			return server.Broadcast(ipc.Event{
				Type:    "close_launcher",
				Payload: []byte("{}"),
			})

		case "open_app":
			var p struct {
				App     string `json:"app"`
				Subview string `json:"subview,omitempty"`
			}
			_ = json.Unmarshal(action.Args, &p)
			log.Info("Uygulama açma isteği alındı (open_app)", "app", p.App)
			payloadBytes, _ := json.Marshal(p)
			return server.Broadcast(ipc.Event{
				Type:    "open_app",
				Payload: payloadBytes,
			})

		case "close_app":
			var p struct {
				App     string `json:"app"`
				Subview string `json:"subview,omitempty"`
			}
			_ = json.Unmarshal(action.Args, &p)
			log.Info("Uygulama kapatma isteği alındı (close_app)", "app", p.App)
			payloadBytes, _ := json.Marshal(p)
			return server.Broadcast(ipc.Event{
				Type:    "close_app",
				Payload: payloadBytes,
			})

		case "toggle_app":
			var p struct {
				App     string `json:"app"`
				Subview string `json:"subview,omitempty"`
			}
			_ = json.Unmarshal(action.Args, &p)
			log.Info("Uygulama tetikleme isteği alındı (toggle_app)", "app", p.App)
			if p.App == "snipping" || p.App == "snip" || p.App == "capture" {
				mode := p.Subview
				if mode == "" {
					mode = "SS"
				}
				go func() {
					if captureMgr != nil {
						res, err := captureMgr.FreezeScreen(mode)
						if err != nil {
							log.Error("Ekran dondurulamadı", "err", err)
						}
						payloadBytes, _ := json.Marshal(res)
						_ = server.Broadcast(ipc.Event{
							Type:    "screen_frozen",
							Payload: payloadBytes,
						})
					}
				}()
				return nil
			}
			payloadBytes, _ := json.Marshal(p)
			return server.Broadcast(ipc.Event{
				Type:    "toggle_app",
				Payload: payloadBytes,
			})

		case "toggle_control_center", "open_control_center", "close_control_center",
			"toggle_settings", "open_settings", "close_settings",
			"toggle_themes", "open_themes",
			"toggle_notifications", "open_notifications",
			"toggle_power_menu", "open_power_menu",
			"toggle_media_player", "open_media_player",
			"toggle_calendar", "open_calendar",
			"toggle_clipboard", "open_clipboard",
			"toggle_clock", "open_clock",
			"toggle_wifi_view", "open_wifi",
			"toggle_bluetooth_view", "open_bluetooth",
			"toggle_audio_mixer", "open_audio_mixer",
			"toggle_mixer", "open_mixer",
			"toggle_weather", "open_weather",
			"toggle_color_picker", "open_color_picker":
			log.Info("Uygulama kısayol aksiyonu alındı", "action", action.Name)
			payloadBytes := action.Args
			if len(payloadBytes) == 0 {
				payloadBytes = []byte("{}")
			}
			return server.Broadcast(ipc.Event{
				Type:    action.Name,
				Payload: payloadBytes,
			})

		case "get_currency_rates":
			if currencyMgr == nil {
				return fmt.Errorf("kur servisi devrede değil")
			}
			rates := currencyMgr.GetRates()
			payloadBytes, _ := json.Marshal(rates)
			return server.Broadcast(ipc.Event{
				Type:    "currency_rates_update",
				Payload: payloadBytes,
			})

		case "sync_currency_rates":
			if currencyMgr == nil {
				return fmt.Errorf("kur servisi devrede değil")
			}
			go func() {
				syncCtx, cancel := context.WithTimeout(context.Background(), 25*time.Second)
				defer cancel()
				if err := currencyMgr.SyncRates(syncCtx); err != nil {
					log.Warn("Manuel kur senkronizasyon hatası", "err", err)
				}
			}()
			return nil

		case "reload_currency_config":
			if currencyMgr == nil {
				return fmt.Errorf("kur servisi devrede değil")
			}
			return currencyMgr.ReloadConfig()

		case "get_weather":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			st := weatherMgr.GetState()
			payloadBytes, _ := json.Marshal(st)
			return server.Broadcast(ipc.Event{
				Type:    "weather_update",
				Payload: payloadBytes,
			})

		case "refresh_weather", "sync_weather":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			go func() {
				syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
				defer cancel()
				if err := weatherMgr.Refresh(syncCtx); err != nil {
					log.Warn("Manuel hava durumu yenileme hatası", "err", err)
				}
			}()
			return nil

		case "search_weather_cities":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			var p struct {
				Query string `json:"query"`
			}
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			go func(q string) {
				searchCtx, cancel := context.WithTimeout(context.Background(), 12*time.Second)
				defer cancel()
				results, err := weatherMgr.SearchCities(searchCtx, q)
				resPayload := weather.CitySearchResultPayload{
					Query:   q,
					Results: results,
				}
				if err != nil {
					resPayload.Error = err.Error()
					resPayload.Results = []weather.WeatherCity{}
				}
				payloadBytes, _ := json.Marshal(resPayload)
				_ = server.Broadcast(ipc.Event{
					Type:    "weather_city_search_results",
					Payload: payloadBytes,
				})
			}(p.Query)
			return nil

		case "set_weather_city":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			var p struct {
				ID        string  `json:"id"`
				Name      string  `json:"name"`
				Admin1    string  `json:"admin1"`
				Country   string  `json:"country"`
				Latitude  float64 `json:"latitude"`
				Longitude float64 `json:"longitude"`
				Timezone  string  `json:"timezone"`
			}
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("geçersiz şehir parametresi: %w", err)
			}
			go func() {
				syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
				defer cancel()
				if p.Name != "" {
					city := weather.WeatherCity{
						ID:        p.ID,
						Name:      p.Name,
						Admin1:    p.Admin1,
						Country:   p.Country,
						Latitude:  p.Latitude,
						Longitude: p.Longitude,
						Timezone:  p.Timezone,
					}
					if err := weatherMgr.SetActiveCity(syncCtx, city); err != nil {
						log.Warn("Aktif şehir güncellenemedi", "err", err)
					}
				} else if p.ID != "" {
					if err := weatherMgr.SetActiveCityByID(syncCtx, p.ID); err != nil {
						log.Warn("Kayıtlı şehre geçilemedi", "id", p.ID, "err", err)
					}
				}
			}()
			return nil

		case "add_weather_city":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			var p struct {
				ID        string  `json:"id"`
				Name      string  `json:"name"`
				Admin1    string  `json:"admin1"`
				Country   string  `json:"country"`
				Latitude  float64 `json:"latitude"`
				Longitude float64 `json:"longitude"`
				Timezone  string  `json:"timezone"`
				Activate  *bool   `json:"activate"`
			}
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("geçersiz şehir ekleme parametresi: %w", err)
			}
			activate := true
			if p.Activate != nil {
				activate = *p.Activate
			}
			go func() {
				syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
				defer cancel()
				city := weather.WeatherCity{
					ID:        p.ID,
					Name:      p.Name,
					Admin1:    p.Admin1,
					Country:   p.Country,
					Latitude:  p.Latitude,
					Longitude: p.Longitude,
					Timezone:  p.Timezone,
				}
				if err := weatherMgr.AddCity(syncCtx, city, activate); err != nil {
					log.Warn("Şehir eklenemedi", "err", err)
				}
			}()
			return nil

		case "remove_weather_city":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			var p struct {
				ID string `json:"id"`
			}
			if err := json.Unmarshal(action.Args, &p); err != nil || p.ID == "" {
				return fmt.Errorf("silinecek şehir ID belirtilmelidir")
			}
			go func() {
				syncCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
				defer cancel()
				if err := weatherMgr.RemoveCity(syncCtx, p.ID); err != nil {
					log.Warn("Şehir silinemedi", "id", p.ID, "err", err)
				}
			}()
			return nil

		case "detect_weather_location":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			go func() {
				detCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
				defer cancel()
				if err := weatherMgr.DetectLocation(detCtx); err != nil {
					log.Warn("Otomatik konum tespiti hatası", "err", err)
				}
			}()
			return nil

		case "reload_weather_config":
			if weatherMgr == nil {
				return fmt.Errorf("hava durumu servisi devrede değil")
			}
			return weatherMgr.ReloadConfig()

		case "pick_color":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			var p colorpicker.PickColorPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			go func() {
				if _, err := colorPickerMgr.PickColor(p.Format); err != nil {
					log.Warn("Renk seçimi hatası", "err", err)
				}
			}()
			return nil

		case "get_color_history":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			st := colorPickerMgr.GetState()
			payloadBytes, _ := json.Marshal(st)
			return server.Broadcast(ipc.Event{
				Type:    "color_history_update",
				Payload: payloadBytes,
			})

		case "copy_color":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			var p colorpicker.CopyColorPayload
			if len(action.Args) > 0 {
				if err := json.Unmarshal(action.Args, &p); err != nil {
					return fmt.Errorf("geçersiz copy_color payload: %w", err)
				}
			}
			if _, err := colorPickerMgr.CopyColor(p); err != nil {
				return err
			}
			return nil

		case "toggle_favorite_color":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			var p colorpicker.ToggleFavoritePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("geçersiz toggle_favorite_color payload: %w", err)
			}
			if _, err := colorPickerMgr.ToggleFavorite(p.Hex); err != nil {
				return err
			}
			return nil

		case "delete_color_item":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			var p colorpicker.DeleteColorPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("geçersiz delete_color_item payload: %w", err)
			}
			if _, err := colorPickerMgr.DeleteColor(p.Hex, p.FromFavorites); err != nil {
				return err
			}
			return nil

		case "clear_color_history":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			if _, err := colorPickerMgr.ClearHistory(); err != nil {
				return err
			}
			return nil

		case "set_color_format":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			var p colorpicker.SetFormatPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("geçersiz set_color_format payload: %w", err)
			}
			if _, err := colorPickerMgr.SetFormat(p.Format); err != nil {
				return err
			}
			return nil

		case "reload_color_picker_config":
			if colorPickerMgr == nil {
				return fmt.Errorf("renk seçici servisi devrede değil")
			}
			colorPickerMgr.ReloadConfig()
			return nil

		case "freeze_screen":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			var p capture.FreezeScreenPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			mode := p.Mode
			if mode == "" {
				mode = "SS"
			}
			go func() {
				res, err := captureMgr.FreezeScreen(mode)
				if err != nil {
					log.Error("Ekran dondurulamadı", "err", err)
				}
				payloadBytes, _ := json.Marshal(res)
				_ = server.Broadcast(ipc.Event{
					Type:    "screen_frozen",
					Payload: payloadBytes,
				})
			}()
			return nil

		case "capture_screenshot":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			var p capture.CaptureScreenshotPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			res, err := captureMgr.CaptureScreenshot(p)
			payloadBytes, _ := json.Marshal(res)
			_ = server.Broadcast(ipc.Event{
				Type:    "screenshot_captured",
				Payload: payloadBytes,
			})
			return err

		case "capture_ocr":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			var p capture.CaptureOCRPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			res, err := captureMgr.CaptureOCR(p)
			payloadBytes, _ := json.Marshal(res)
			_ = server.Broadcast(ipc.Event{
				Type:    "ocr_completed",
				Payload: payloadBytes,
			})
			return err

		case "start_recording":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			var p capture.StartRecordingPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			state, err := captureMgr.StartRecording(p.Geometry)
			if state != nil {
				payloadBytes, _ := json.Marshal(state)
				_ = server.Broadcast(ipc.Event{
					Type:    "recording_state_update",
					Payload: payloadBytes,
				})
			}
			return err

		case "stop_recording":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			res, err := captureMgr.StopRecording()
			if res != nil {
				payloadBytes, _ := json.Marshal(res)
				_ = server.Broadcast(ipc.Event{
					Type:    "recording_finished",
					Payload: payloadBytes,
				})
			}
			return err

		case "toggle_recording":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			recState := captureMgr.GetRecordState()
			if recState.IsRecording {
				res, err := captureMgr.StopRecording()
				if res != nil {
					payloadBytes, _ := json.Marshal(res)
					_ = server.Broadcast(ipc.Event{
						Type:    "recording_finished",
						Payload: payloadBytes,
					})
				}
				return err
			}
			var p capture.StartRecordingPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			state, err := captureMgr.StartRecording(p.Geometry)
			if state != nil {
				payloadBytes, _ := json.Marshal(state)
				_ = server.Broadcast(ipc.Event{
					Type:    "recording_state_update",
					Payload: payloadBytes,
				})
			}
			return err

		case "open_annotator":
			if captureMgr == nil {
				return fmt.Errorf("ekran yakalama servisi devrede değil")
			}
			var p capture.OpenAnnotatorPayload
			if len(action.Args) > 0 {
				_ = json.Unmarshal(action.Args, &p)
			}
			return captureMgr.OpenAnnotator(p.FilePath)

		case "get_hypr_state":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			state, err := hyprMgr.GetState()
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "set_hypr_profile":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.SetProfilePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_hypr_profile args çözülemedi: %w", err)
			}
			state, err := hyprMgr.SetProfile(p.Category, p.Name)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "preview_hypr_eval":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.PreviewEvalPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("preview_hypr_eval args çözülemedi: %w", err)
			}
			out, err := hyprMgr.PreviewEval(p.Lua)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(map[string]string{"output": out})
			return server.Broadcast(ipc.Event{
				Type:    "hypr_preview_result",
				Payload: payloadBytes,
			})

		case "save_custom_curve":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.SaveCustomCurvePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("save_custom_curve args çözülemedi: %w", err)
			}
			if err := hyprMgr.SaveCustomCurve(p.Name, p.Points); err != nil {
				return err
			}
			state, _ := hyprMgr.GetState()
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "apply_hypr_appearance":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.ApplyAppearancePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("apply_hypr_appearance args çözülemedi: %w", err)
			}
			state, err := hyprMgr.ApplyAppearance(p)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "apply_hypr_animations":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.ApplyAnimationsPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("apply_hypr_animations args çözülemedi: %w", err)
			}
			state, err := hyprMgr.ApplyAnimations(p)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "apply_hypr_preset":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.ApplyPresetPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("apply_hypr_preset args çözülemedi: %w", err)
			}
			state, err := hyprMgr.ApplyPreset(p.Kind, p.PresetID)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "save_hypr_preset":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.SavePresetPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("save_hypr_preset args çözülemedi: %w", err)
			}
			state, err := hyprMgr.SavePreset(p)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "delete_hypr_preset":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.DeletePresetPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_hypr_preset args çözülemedi: %w", err)
			}
			state, err := hyprMgr.DeletePreset(p.Kind, p.PresetID)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "set_hypr_gamemode":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.SetGameModePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("set_hypr_gamemode args çözülemedi: %w", err)
			}
			state, err := hyprMgr.SetGameMode(p.Enabled)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "save_custom_border":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.SaveCustomBorderPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("save_custom_border args çözülemedi: %w", err)
			}
			state, err := hyprMgr.SaveCustomBorder(p)
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "hypr_state_update",
				Payload: payloadBytes,
			})

		case "get_window_rules":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			state, err := hyprMgr.GetWindowRulesState()
			if err != nil {
				return err
			}
			payloadBytes, _ := json.Marshal(state)
			return server.Broadcast(ipc.Event{
				Type:    "window_rules_update",
				Payload: payloadBytes,
			})

		case "save_window_rule":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.SaveWindowRulePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("save_window_rule args çözülemedi: %w", err)
			}
			autoApply := true
			if p.AutoApply != nil {
				autoApply = *p.AutoApply
			}
			if _, err := hyprMgr.SaveWindowRule(p.Rule, autoApply); err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			return nil

		case "delete_window_rule":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.DeleteWindowRulePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("delete_window_rule args çözülemedi: %w", err)
			}
			autoApply := true
			if p.AutoApply != nil {
				autoApply = *p.AutoApply
			}
			if _, err := hyprMgr.DeleteWindowRule(p.ID, autoApply); err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			return nil

		case "toggle_window_rule":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.ToggleWindowRulePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("toggle_window_rule args çözülemedi: %w", err)
			}
			autoApply := true
			if p.AutoApply != nil {
				autoApply = *p.AutoApply
			}
			if _, err := hyprMgr.ToggleWindowRule(p.ID, p.Enabled, autoApply); err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			return nil

		case "reorder_window_rules":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.ReorderWindowRulesPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("reorder_window_rules args çözülemedi: %w", err)
			}
			autoApply := true
			if p.AutoApply != nil {
				autoApply = *p.AutoApply
			}
			if _, err := hyprMgr.ReorderWindowRules(p.IDs, autoApply); err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			return nil

		case "duplicate_window_rule":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			var p hyprland.DuplicateWindowRulePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("duplicate_window_rule args çözülemedi: %w", err)
			}
			autoApply := true
			if p.AutoApply != nil {
				autoApply = *p.AutoApply
			}
			if _, err := hyprMgr.DuplicateWindowRule(p.ID, autoApply); err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			return nil

		case "apply_window_rules":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			if _, err := hyprMgr.ApplyWindowRules(); err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			return nil

		case "get_active_windows":
			if hyprMgr == nil {
				return fmt.Errorf("hyprland servisi devrede değil")
			}
			wins, err := hyprMgr.GetActiveWindows()
			if err != nil {
				errBytes, _ := json.Marshal(map[string]string{"message": err.Error()})
				_ = server.Broadcast(ipc.Event{Type: "window_rules_error", Payload: errBytes})
				return err
			}
			payloadBytes, _ := json.Marshal(wins)
			return server.Broadcast(ipc.Event{
				Type:    "active_windows_data",
				Payload: payloadBytes,
			})

		case "start_window_pick":
			return server.Broadcast(ipc.Event{
				Type:    "window_pick_started",
				Payload: json.RawMessage(`{}`),
			})

		case "window_picked":
			var p hyprland.WindowPickedPayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("window_picked args çözülemedi: %w", err)
			}
			payloadBytes, _ := json.Marshal(p)
			return server.Broadcast(ipc.Event{
				Type:    "window_picked",
				Payload: payloadBytes,
			})

		case "keyring_submit_response":
			if keyringMgr == nil {
				return fmt.Errorf("keyring servisi devrede değil")
			}
			var p keyring.SubmitResponsePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("keyring_submit_response args çözülemedi: %w", err)
			}
			return keyringMgr.SubmitPassword(p.ID, p.Password, p.Remember)

		case "keyring_confirm_response":
			if keyringMgr == nil {
				return fmt.Errorf("keyring servisi devrede değil")
			}
			var p keyring.ConfirmResponsePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("keyring_confirm_response args çözülemedi: %w", err)
			}
			return keyringMgr.ConfirmAction(p.ID, p.Confirmed, p.Remember)

		case "keyring_cancel_response":
			if keyringMgr == nil {
				return fmt.Errorf("keyring servisi devrede değil")
			}
			var p keyring.CancelResponsePayload
			if err := json.Unmarshal(action.Args, &p); err != nil {
				return fmt.Errorf("keyring_cancel_response args çözülemedi: %w", err)
			}
			return keyringMgr.CancelPrompt(p.ID)
		}

		return nil
	})

	// Server'ı ayrı bir Goroutine'de başlat
	go func() {
		log.Info("IPC Sunucusu başlatılıyor... ", "socket", socketPath)
		if err := server.Start(); err != nil {
			log.Error("IPC Sunucusu hatası", "err", err)
		}
	}()

	monitorMgr := monitors.NewManager(server, btMgr)
	monitorMgr.Start(ctx)
	defer monitorMgr.Stop()

	<-ctx.Done()
	log.Info("süreç durduruluyor... ")

	// Socket dosyasını temizle
	_ = os.Remove(socketPath)
}
