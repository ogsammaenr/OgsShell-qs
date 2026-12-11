.pragma library

// ============================================================================
// ControlCenterCatalog.js
// Shared Widget Registry, Built-in Presets, Collision & Geometry Engine
// Used by both shell/ (ControlCenterMain) and settings_app/ (ControlCenterPage)
// ============================================================================

var STYLES = [
  { id: "glass", name: "Glass", desc: "Buzlu cam bento kartları" },
  { id: "pill",  name: "Liquid Pill", desc: "visionOS yumuşak kapsüller & halkalar" },
  { id: "swiss", name: "Swiss Grid", desc: "Tek parça OLED tuval & ince hairline çizgiler" }
];

var WIDGETS = [
  {
    id: "connectivity_duo",
    name: "Bağlantı Grubu",
    shortName: "Ağ + BT",
    icon: "󰤨",
    category: "Bağlantı",
    description: "Wi-Fi / Ethernet ve Bluetooth'u tek kartta gruplar",
    minW: 2, maxW: 4, minH: 2, maxH: 3, defaultW: 2, defaultH: 2
  },
  {
    id: "wifi",
    name: "Wi-Fi / Ethernet",
    shortName: "Wi-Fi",
    icon: "󰤨",
    category: "Bağlantı",
    description: "Ağ bağlantı durumu, anlık aç/kapat ve ağ listesi",
    minW: 1, maxW: 4, minH: 1, maxH: 2, defaultW: 2, defaultH: 1
  },
  {
    id: "bluetooth",
    name: "Bluetooth",
    shortName: "Bluetooth",
    icon: "󰂯",
    category: "Bağlantı",
    description: "Adaptör gücü, bağlı aygıt adı ve Bluetooth yönetimi",
    minW: 1, maxW: 4, minH: 1, maxH: 2, defaultW: 2, defaultH: 1
  },
  {
    id: "brightness",
    name: "Ekran Parlaklığı",
    shortName: "Parlaklık",
    icon: "󰃟",
    category: "Sürgüler",
    description: "Yatay kapsül veya dikey sütun (h > w) ekran parlaklığı",
    minW: 1, maxW: 8, minH: 1, maxH: 4, defaultW: 4, defaultH: 1
  },
  {
    id: "volume",
    name: "Ses Düzeyi",
    shortName: "Ses",
    icon: "󰕾",
    category: "Sürgüler",
    description: "Canlı PipeWire ses sürgüsü (%150 Boost, yatay veya dikey)",
    minW: 1, maxW: 8, minH: 1, maxH: 4, defaultW: 4, defaultH: 1
  },
  {
    id: "mixer",
    name: "Ses Mikseri",
    shortName: "Mikser",
    icon: "󰺢",
    category: "Sürgüler",
    description: "Uygulama sesleri ve çıkış aygıtı karıştırıcısı",
    minW: 1, maxW: 2, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "mic",
    name: "Mikrofon",
    shortName: "Mikrofon",
    icon: "󰍬",
    category: "Sürgüler",
    description: "Canlı PipeWire mikrofon susturma ve giriş seviyesi sürgüsü",
    minW: 1, maxW: 6, minH: 1, maxH: 3, defaultW: 1, defaultH: 1
  },
  {
    id: "night_light",
    name: "Gece Işığı",
    shortName: "Gece Işığı",
    icon: "󰖔",
    category: "Sürgüler",
    description: "hyprsunset mavi ışık filtresi (1×1 aç/kapat · büyük modda 2000K–6500K sürgü)",
    minW: 1, maxW: 6, minH: 1, maxH: 3, defaultW: 1, defaultH: 1
  },
  {
    id: "focus",
    name: "Odak Modu",
    shortName: "Odak",
    icon: "󰈈",
    category: "Hızlı Aksiyonlar",
    description: "Dikkat dağıtıcı öğeleri gizleyen odak modu anahtarı",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "notifications",
    name: "Bildirimler & DND",
    shortName: "Bildirim",
    icon: "󰂚",
    category: "Hızlı Aksiyonlar",
    description: "Okunmamış bildirim sayacı, DND durumu ve bildirim merkezi",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "theme",
    name: "Tema & Duvar Kağıdı",
    shortName: "Tema",
    icon: "󰔎",
    category: "Hızlı Aksiyonlar",
    description: "Sol tık tema galerisi, sağ tık sıradaki duvar kağıdı",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "clipboard",
    name: "Pano Geçmişi",
    shortName: "Pano",
    icon: "󰅍",
    category: "Hızlı Aksiyonlar",
    description: "Kopyalama geçmişi ve sabitlenmiş metin parçacıkları",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "media",
    name: "Mini Medya",
    shortName: "Medya",
    icon: "󰎆",
    category: "Medya & Araçlar",
    description: "Aktif MPRIS parça bilgisi ve oynat/duraklat/sonraki kontrolü",
    minW: 2, maxW: 6, minH: 1, maxH: 2, defaultW: 3, defaultH: 1
  },
  {
    id: "gamemode",
    name: "Oyun Modu",
    shortName: "Oyun",
    icon: "󰊗",
    category: "Medya & Araçlar",
    description: "Hyprland performans / oyun modu anlık anahtarı",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "capture",
    name: "Ekran Görüntüsü",
    shortName: "SS",
    icon: "󰹑",
    category: "Medya & Araçlar",
    description: "Alan seçerek anlık ekran görüntüsü alır ve panoya kopyalar",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "ocr",
    name: "OCR Metin Tanıma",
    shortName: "OCR",
    icon: "󰍉",
    category: "Medya & Araçlar",
    description: "Ekrandaki alandan Türkçe/İngilizce metin okuyup panoya kopyalar",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "record",
    name: "Ekran Kaydı",
    shortName: "Kayıt",
    icon: "󰑋",
    category: "Medya & Araçlar",
    description: "Tek tıkla MP4 ekran kaydı başlatır/durdurur ve canlı süre gösterir",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "capture_suite",
    name: "Yakalama Paketi",
    shortName: "SS·OCR·Kayıt",
    icon: "󰄀",
    category: "Medya & Araçlar",
    description: "Ekran Görüntüsü, OCR ve Ekran Kaydı tek bir birleşik widget'ta",
    minW: 2, maxW: 6, minH: 1, maxH: 2, defaultW: 3, defaultH: 1
  },
  {
    id: "color_picker",
    name: "Renk Seçici",
    shortName: "Renk",
    icon: "󰈊",
    category: "Medya & Araçlar",
    description: "Sol tık renk geçmişi & stüdyo · Sağ tık hyprpicker ile ekrandan seç",
    minW: 1, maxW: 3, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "currency",
    name: "Canlı Kur",
    shortName: "Kurlar",
    icon: "󰆬",
    category: "Bilgi & Yaşam",
    description: "USD, EUR ve BTC canlı kurları (tıkla: anında güncelle)",
    minW: 2, maxW: 6, minH: 1, maxH: 2, defaultW: 3, defaultH: 1
  },
  {
    id: "weather",
    name: "Hava Durumu",
    shortName: "Hava",
    icon: "󰖕",
    category: "Bilgi & Yaşam",
    description: "Canlı hava durumu kartı (tıkla: saatlik & 7 günlük tahmin uygulaması)",
    minW: 1, maxW: 4, minH: 1, maxH: 2, defaultW: 2, defaultH: 1
  },
  {
    id: "telemetry",
    name: "Sistem Telemetri",
    shortName: "Sistem",
    icon: "󰍛",
    category: "Sistem",
    description: "CPU, RAM, GPU ve ağ hızı (tıkla: çentiğin yanına sabitle)",
    minW: 2, maxW: 6, minH: 1, maxH: 3, defaultW: 3, defaultH: 1
  },
  {
    id: "keyboard",
    name: "Klavye Düzeni",
    shortName: "Klavye",
    icon: "󰌌",
    category: "Sistem",
    description: "Aktif klavye dili rozeti ve hızlı düzen değiştirici",
    minW: 1, maxW: 2, minH: 1, maxH: 2, defaultW: 1, defaultH: 1
  },
  {
    id: "settings",
    name: "Ayarlar",
    shortName: "Ayarlar",
    icon: "󰒓",
    category: "Sistem",
    description: "ogsShell Sistem Ayarları uygulamasını açar",
    minW: 1, maxW: 2, minH: 1, maxH: 1, defaultW: 1, defaultH: 1
  },
  {
    id: "power",
    name: "Güç Menüsü",
    shortName: "Güç",
    icon: "󰐥",
    category: "Sistem",
    description: "Tam ekran oturum ve güç menüsünü açar",
    minW: 1, maxW: 2, minH: 1, maxH: 1, defaultW: 1, defaultH: 1
  },
  {
    id: "edit_layout",
    name: "Düzeni Özelleştir",
    shortName: "Düzenle",
    icon: "󰏫",
    category: "Sistem",
    description: "Ayarlar uygulamasında Kontrol Merkezi Grid Stüdyosu'nu açar",
    minW: 1, maxW: 2, minH: 1, maxH: 1, defaultW: 1, defaultH: 1
  }
];

var PRESETS = [
  {
    id: "bento_cockpit",
    name: "Bento Cockpit",
    desc: "3 sütunlu bento + dikey sürgüler",
    style: "glass",
    columns: 6,
    rows: 4,
    cell_width: 78,
    cell_height: 64,
    gap: 8,
    radius: 16,
    widgets: [
      { id: "connectivity_duo", x: 0, y: 0, w: 2, h: 3 },
      { id: "brightness",       x: 2, y: 0, w: 1, h: 3 },
      { id: "volume",           x: 3, y: 0, w: 1, h: 3 },
      { id: "focus",            x: 4, y: 0, w: 1, h: 1 },
      { id: "notifications",    x: 5, y: 0, w: 1, h: 1 },
      { id: "theme",            x: 4, y: 1, w: 1, h: 2 },
      { id: "clipboard",        x: 5, y: 1, w: 1, h: 2 },
      { id: "keyboard",         x: 0, y: 3, w: 1, h: 1 },
      { id: "telemetry",        x: 1, y: 3, w: 3, h: 1 },
      { id: "mixer",            x: 4, y: 3, w: 1, h: 1 },
      { id: "power",            x: 5, y: 3, w: 1, h: 1 }
    ]
  },
  {
    id: "compact_pro",
    name: "Compact Pro",
    desc: "Kompakt klasik düzen + görünür Mikser",
    style: "glass",
    columns: 6,
    rows: 5,
    cell_width: 74,
    cell_height: 48,
    gap: 8,
    radius: 14,
    widgets: [
      { id: "connectivity_duo", x: 0, y: 0, w: 3, h: 2 },
      { id: "focus",            x: 3, y: 0, w: 1, h: 1 },
      { id: "notifications",    x: 4, y: 0, w: 1, h: 1 },
      { id: "settings",         x: 5, y: 0, w: 1, h: 1 },
      { id: "theme",            x: 3, y: 1, w: 1, h: 1 },
      { id: "clipboard",        x: 4, y: 1, w: 1, h: 1 },
      { id: "power",            x: 5, y: 1, w: 1, h: 1 },
      { id: "brightness",       x: 0, y: 2, w: 6, h: 1 },
      { id: "volume",           x: 0, y: 3, w: 5, h: 1 },
      { id: "mixer",            x: 5, y: 3, w: 1, h: 1 },
      { id: "keyboard",         x: 0, y: 4, w: 1, h: 1 },
      { id: "telemetry",        x: 1, y: 4, w: 4, h: 1 },
      { id: "gamemode",         x: 5, y: 4, w: 1, h: 1 }
    ]
  },
  {
    id: "spatial_horizon",
    name: "Spatial Horizon",
    desc: "Geniş panoramik + Medya + Telemetri Kulesi",
    style: "glass",
    columns: 8,
    rows: 4,
    cell_width: 70,
    cell_height: 54,
    gap: 8,
    radius: 15,
    widgets: [
      { id: "wifi",          x: 0, y: 0, w: 2, h: 1 },
      { id: "bluetooth",     x: 0, y: 1, w: 2, h: 1 },
      { id: "focus",         x: 0, y: 2, w: 1, h: 1 },
      { id: "notifications", x: 1, y: 2, w: 1, h: 1 },
      { id: "gamemode",      x: 0, y: 3, w: 1, h: 1 },
      { id: "capture",       x: 1, y: 3, w: 1, h: 1 },
      { id: "media",         x: 2, y: 0, w: 4, h: 1 },
      { id: "brightness",    x: 2, y: 1, w: 4, h: 1 },
      { id: "volume",        x: 2, y: 2, w: 3, h: 1 },
      { id: "mixer",         x: 5, y: 2, w: 1, h: 1 },
      { id: "theme",         x: 2, y: 3, w: 2, h: 1 },
      { id: "clipboard",     x: 4, y: 3, w: 1, h: 1 },
      { id: "keyboard",      x: 5, y: 3, w: 1, h: 1 },
      { id: "telemetry",     x: 6, y: 0, w: 2, h: 3 },
      { id: "settings",      x: 6, y: 3, w: 1, h: 1 },
      { id: "power",         x: 7, y: 3, w: 1, h: 1 }
    ]
  },
  {
    id: "swiss_grid",
    name: "Swiss Grid",
    desc: "Kart kalabalığı yok · İnce çizgili hassas ızgara",
    style: "swiss",
    columns: 6,
    rows: 5,
    cell_width: 76,
    cell_height: 52,
    gap: 0,
    radius: 0,
    widgets: [
      { id: "wifi",          x: 0, y: 0, w: 3, h: 1 },
      { id: "bluetooth",     x: 3, y: 0, w: 3, h: 1 },
      { id: "focus",         x: 0, y: 1, w: 1, h: 1 },
      { id: "notifications", x: 1, y: 1, w: 2, h: 1 },
      { id: "theme",         x: 3, y: 1, w: 2, h: 1 },
      { id: "clipboard",     x: 5, y: 1, w: 1, h: 1 },
      { id: "brightness",    x: 0, y: 2, w: 6, h: 1 },
      { id: "volume",        x: 0, y: 3, w: 5, h: 1 },
      { id: "mixer",         x: 5, y: 3, w: 1, h: 1 },
      { id: "keyboard",      x: 0, y: 4, w: 1, h: 1 },
      { id: "telemetry",     x: 1, y: 4, w: 3, h: 1 },
      { id: "settings",      x: 4, y: 4, w: 1, h: 1 },
      { id: "power",         x: 5, y: 4, w: 1, h: 1 }
    ]
  },
  {
    id: "liquid_pill",
    name: "Liquid Pill",
    desc: "visionOS yuvarlak kapsüller & radial halkalar",
    style: "pill",
    columns: 6,
    rows: 4,
    cell_width: 78,
    cell_height: 66,
    gap: 10,
    radius: 26,
    widgets: [
      { id: "wifi",          x: 0, y: 0, w: 3, h: 1 },
      { id: "bluetooth",     x: 3, y: 0, w: 3, h: 1 },
      { id: "focus",         x: 0, y: 1, w: 1, h: 1 },
      { id: "notifications", x: 1, y: 1, w: 1, h: 1 },
      { id: "theme",         x: 2, y: 1, w: 1, h: 1 },
      { id: "brightness",    x: 3, y: 1, w: 3, h: 1 },
      { id: "clipboard",     x: 0, y: 2, w: 1, h: 1 },
      { id: "gamemode",      x: 1, y: 2, w: 1, h: 1 },
      { id: "capture",       x: 2, y: 2, w: 1, h: 1 },
      { id: "volume",        x: 3, y: 2, w: 2, h: 1 },
      { id: "mixer",         x: 5, y: 2, w: 1, h: 1 },
      { id: "telemetry",     x: 0, y: 3, w: 3, h: 1 },
      { id: "keyboard",      x: 3, y: 3, w: 1, h: 1 },
      { id: "settings",      x: 4, y: 3, w: 1, h: 1 },
      { id: "power",         x: 5, y: 3, w: 1, h: 1 }
    ]
  }
];

function cloneObj(obj) {
  return JSON.parse(JSON.stringify(obj));
}

function getWidgetMeta(widgetId) {
  for (var i = 0; i < WIDGETS.length; i++) {
    if (WIDGETS[i].id === widgetId) return WIDGETS[i];
  }
  return null;
}

function getPreset(presetId) {
  for (var i = 0; i < PRESETS.length; i++) {
    if (PRESETS[i].id === presetId) return cloneObj(PRESETS[i]);
  }
  return cloneObj(PRESETS[0]);
}

function getDefaultConfig() {
  var p = getPreset("bento_cockpit");
  return {
    preset: p.id,
    style: p.style,
    columns: p.columns,
    rows: p.rows,
    cell_width: p.cell_width,
    cell_height: p.cell_height,
    gap: p.gap,
    radius: p.radius,
    show_edit_button: true,
    widgets: p.widgets
  };
}

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

function rectsOverlap(ax, ay, aw, ah, bx, by, bw, bh) {
  return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
}

function canPlace(widgets, ignoreId, x, y, w, h, cols, maxRows) {
  if (x < 0 || y < 0 || w < 1 || h < 1) return false;
  if (x + w > cols || y + h > maxRows) return false;
  for (var i = 0; i < widgets.length; i++) {
    var it = widgets[i];
    if (it.id === ignoreId) continue;
    if (rectsOverlap(x, y, w, h, it.x, it.y, it.w, it.h)) {
      return false;
    }
  }
  return true;
}

function getOverlappingWidgets(widgets, ignoreId, x, y, w, h) {
  var hits = [];
  for (var i = 0; i < widgets.length; i++) {
    var it = widgets[i];
    if (it.id === ignoreId) continue;
    if (rectsOverlap(x, y, w, h, it.x, it.y, it.w, it.h)) {
      hits.push(it);
    }
  }
  return hits;
}

function findFirstFreeSlot(widgets, w, h, cols, maxRows) {
  for (var row = 0; row <= maxRows - h; row++) {
    for (var col = 0; col <= cols - w; col++) {
      if (canPlace(widgets, "", col, row, w, h, cols, maxRows)) {
        return { x: col, y: row };
      }
    }
  }
  return null;
}

function computeUsedRows(widgets, minRows) {
  var maxR = minRows || 1;
  if (!widgets || !widgets.length) return maxR;
  for (var i = 0; i < widgets.length; i++) {
    var endY = (widgets[i].y || 0) + (widgets[i].h || 1);
    if (endY > maxR) maxR = endY;
  }
  return clamp(maxR, 1, 6);
}

function sanitizeConfig(raw) {
  var def = getDefaultConfig();
  if (!raw || typeof raw !== "object") return def;

  var style = (raw.style === "pill" || raw.style === "swiss" || raw.style === "glass") ? raw.style : def.style;
  var cols = clamp(Math.round(Number(raw.columns !== undefined ? raw.columns : def.columns)), 4, 8);
  var rows = clamp(Math.round(Number(raw.rows !== undefined ? raw.rows : def.rows)), 2, 6);
  var cellW = clamp(Math.round(Number(raw.cell_width !== undefined ? raw.cell_width : def.cell_width)), 52, 100);
  var cellH = clamp(Math.round(Number(raw.cell_height !== undefined ? raw.cell_height : def.cell_height)), 42, 86);
  var gap = clamp(Math.round(Number(raw.gap !== undefined ? raw.gap : (style === "swiss" ? 0 : def.gap))), 0, 16);
  var radius = clamp(Math.round(Number(raw.radius !== undefined ? raw.radius : (style === "swiss" ? 0 : (style === "pill" ? 26 : def.radius)))), 0, 32);
  var showEdit = raw.show_edit_button !== undefined ? !!raw.show_edit_button : true;
  var preset = raw.preset ? ("" + raw.preset) : "custom";

  var cleanWidgets = [];
  var seen = {};
  var src = Array.isArray(raw.widgets) && raw.widgets.length > 0 ? raw.widgets : def.widgets;
  for (var i = 0; i < src.length; i++) {
    var item = src[i];
    if (!item || !item.id || seen[item.id]) continue;
    var meta = getWidgetMeta(item.id);
    if (!meta) continue;
    var w = clamp(Math.round(Number(item.w || meta.defaultW)), meta.minW, Math.min(meta.maxW, cols));
    var h = clamp(Math.round(Number(item.h || meta.defaultH)), meta.minH, Math.min(meta.maxH, 6));
    var x = clamp(Math.round(Number(item.x !== undefined ? item.x : 0)), 0, Math.max(0, cols - w));
    var y = clamp(Math.round(Number(item.y !== undefined ? item.y : 0)), 0, Math.max(0, 6 - h));

    if (!canPlace(cleanWidgets, item.id, x, y, w, h, cols, 6)) {
      var slot = findFirstFreeSlot(cleanWidgets, w, h, cols, 6);
      if (!slot) continue;
      x = slot.x;
      y = slot.y;
    }
    seen[item.id] = true;
    cleanWidgets.push({ id: item.id, x: x, y: y, w: w, h: h });
  }

  if (cleanWidgets.length === 0) {
    cleanWidgets = def.widgets;
  }

  var usedRows = computeUsedRows(cleanWidgets, rows);
  return {
    preset: preset,
    style: style,
    columns: cols,
    rows: clamp(Math.max(rows, usedRows), 2, 6),
    cell_width: cellW,
    cell_height: cellH,
    gap: gap,
    radius: radius,
    show_edit_button: showEdit,
    widgets: cleanWidgets
  };
}

function computeGridPixelSize(ccConfig) {
  var cfg = sanitizeConfig(ccConfig);
  var usedRows = computeUsedRows(cfg.widgets, 2);
  var gridW = cfg.columns * cfg.cell_width + Math.max(0, cfg.columns - 1) * cfg.gap;
  var gridH = usedRows * cfg.cell_height + Math.max(0, usedRows - 1) * cfg.gap;
  return {
    usedRows: usedRows,
    gridWidth: gridW,
    gridHeight: gridH,
    // DynamicIsland expandedLayer adds 14px margins on each side = 28px total
    islandWidth: clamp(gridW + 28, 340, 700),
    islandHeight: clamp(gridH + 28, 170, 440)
  };
}
