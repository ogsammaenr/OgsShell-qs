.pragma library

var monthNames = [
  "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
  "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"
];

var monthShortNames = [
  "Oca", "Şub", "Mar", "Nis", "May", "Haz",
  "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"
];

var weekdayShort = ["Pt", "Sa", "Ça", "Pe", "Cu", "Ct", "Pz"];

var weekdayFull = [
  "Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"
];

var categoryTokens = [
  { key: "accent",  label: "Genel" },
  { key: "cyan",    label: "İş" },
  { key: "orange",  label: "Önemli" },
  { key: "yellow",  label: "Kişisel" },
  { key: "magenta", label: "Özel" },
  { key: "red",     label: "Acil" }
];

var reminderOptions = [
  { minutes: 0,  label: "Anında", allDayLabel: "09:00" },
  { minutes: 5,  label: "5 dk",   allDayLabel: "5 dk" },
  { minutes: 15, label: "15 dk",  allDayLabel: "15 dk" },
  { minutes: 30, label: "30 dk",  allDayLabel: "30 dk" },
  { minutes: 60, label: "1 saat", allDayLabel: "1 saat" }
];

function pad2(n) {
  return n < 10 ? "0" + n : "" + n;
}

function formatDate(d) {
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
}

function todayString() {
  return formatDate(new Date());
}

function parseDate(dateStr) {
  if (!dateStr || typeof dateStr !== "string") return new Date();
  var parts = dateStr.split("-");
  if (parts.length < 3) return new Date();
  var y = parseInt(parts[0], 10);
  var m = parseInt(parts[1], 10);
  var d = parseInt(parts[2], 10);
  if (isNaN(y) || isNaN(m) || isNaN(d)) return new Date();
  // Use local noon to avoid DST midnight shifts
  return new Date(y, m - 1, d, 12, 0, 0);
}

function shiftDate(dateStr, deltaDays) {
  var d = parseDate(dateStr);
  d.setDate(d.getDate() + deltaDays);
  return formatDate(d);
}

function daysBetween(fromStr, toStr) {
  var a = parseDate(fromStr);
  var b = parseDate(toStr);
  return Math.round((b.getTime() - a.getTime()) / 86400000);
}

function isoWeekNumber(dateStr) {
  var d = parseDate(dateStr);
  var tmp = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
  var dayNum = tmp.getUTCDay() || 7;
  tmp.setUTCDate(tmp.getUTCDate() + 4 - dayNum);
  var yearStart = new Date(Date.UTC(tmp.getUTCFullYear(), 0, 1));
  return Math.ceil((((tmp - yearStart) / 86400000) + 1) / 7);
}

function formatTurkishDayTitle(dateStr) {
  var d = parseDate(dateStr);
  return d.getDate() + " " + monthNames[d.getMonth()] + " " + weekdayFull[d.getDay()];
}

function formatTurkishFullDate(dateStr) {
  var d = parseDate(dateStr);
  return d.getDate() + " " + monthNames[d.getMonth()] + " " + d.getFullYear() + " · " + weekdayFull[d.getDay()];
}

function formatTurkishShortDate(dateStr) {
  var d = parseDate(dateStr);
  return d.getDate() + " " + monthShortNames[d.getMonth()];
}

function formatRelativeDayLabel(dateStr, todayStr) {
  var diff = daysBetween(todayStr || todayString(), dateStr);
  if (diff === 0) return "Bugün";
  if (diff === 1) return "Yarın";
  if (diff === -1) return "Dün";
  if (diff > 1) return diff + " gün sonra";
  return Math.abs(diff) + " gün önce";
}

function formatCountdownBadge(daysUntil) {
  if (daysUntil === 0) return "Bugün";
  if (daysUntil === 1) return "Yarın";
  if (daysUntil > 1) return daysUntil + " gün";
  return Math.abs(daysUntil) + "g önce";
}

function formatReminderShort(minutes, allDay) {
  var m = parseInt(minutes, 10);
  if (isNaN(m) || m <= 0) return allDay ? "Sabah 09" : "Anında";
  if (m >= 60 && m % 60 === 0) return (m / 60) + " sa önce";
  return m + " dk önce";
}

// Theme-safe luminance contrast text helper (matches ClockManager.contrastTextOn)
function contrastTextOn(c) {
  if (!c) return "#000000";
  var lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
  return lum > 0.52 ? "#000000" : "#ffffff";
}

// Resolves semantic theme color token (or legacy hex) against live Style singleton
function resolveEventColor(colorVal, styleObj) {
  if (!styleObj) return "#83c092";
  if (!colorVal || typeof colorVal !== "string") return styleObj.accentCyan;

  var key = colorVal.trim().toLowerCase();
  if (key === "accent") return styleObj.accent;
  if (key === "secondary") return styleObj.accentSecondary;
  if (key === "cyan") return styleObj.accentCyan;
  if (key === "green") return styleObj.accentGreen;
  if (key === "orange") return styleObj.accentOrange;
  if (key === "yellow") return styleObj.accentYellow;
  if (key === "magenta" || key === "purple") return styleObj.accentMagenta;
  if (key === "red") return styleObj.accentRed;

  if (key.indexOf("#") === 0 && (key.length === 4 || key.length === 7 || key.length === 9)) {
    return colorVal.trim();
  }
  return styleObj.accentCyan;
}

// Normalizes an existing event's color into one of our semantic token keys for the picker
function normalizeColorToken(colorVal) {
  if (!colorVal || typeof colorVal !== "string") return "cyan";
  var key = colorVal.trim().toLowerCase();
  var valid = ["accent", "cyan", "orange", "yellow", "magenta", "red"];
  for (var i = 0; i < valid.length; i++) {
    if (valid[i] === key) return key;
  }
  if (key === "green") return "accent";
  if (key === "secondary") return "yellow";
  if (key === "purple") return "magenta";
  return "cyan";
}

// =========================================================================
// Single Source of Truth: Turkey National & Diyanet Religious Holidays
// =========================================================================
function getBuiltInHolidaysForYear(year) {
  var holidays = [];

  var national = [
    { m: 1,  d: 1,  name: "Yılbaşı", half: false },
    { m: 4,  d: 23, name: "Ulusal Egemenlik ve Çocuk Bayramı", half: false },
    { m: 5,  d: 1,  name: "Emek ve Dayanışma Günü", half: false },
    { m: 5,  d: 19, name: "Atatürk'ü Anma, Gençlik ve Spor Bayramı", half: false },
    { m: 7,  d: 15, name: "15 Temmuz Demokrasi ve Milli Birlik Günü", half: false },
    { m: 8,  d: 30, name: "Zafer Bayramı", half: false },
    { m: 10, d: 28, name: "Cumhuriyet Bayramı Arefesi", half: true },
    { m: 10, d: 29, name: "Cumhuriyet Bayramı", half: false }
  ];

  for (var i = 0; i < national.length; i++) {
    var item = national[i];
    holidays.push({
      date: year + "-" + pad2(item.m) + "-" + pad2(item.d),
      name: item.name,
      is_half_day: item.half,
      type: "national"
    });
  }

  var religiousEves = {
    2024: { ramadan: "2024-04-09", eid: "2024-06-15" },
    2025: { ramadan: "2025-03-29", eid: "2025-06-05" },
    2026: { ramadan: "2026-03-19", eid: "2026-05-26" },
    2027: { ramadan: "2027-03-09", eid: "2027-05-16" },
    2028: { ramadan: "2028-02-26", eid: "2028-05-04" },
    2029: { ramadan: "2029-02-14", eid: "2029-04-23" },
    2030: { ramadan: "2030-02-04", eid: "2030-04-13" },
    2031: { ramadan: "2031-01-24", eid: "2031-04-02" },
    2032: { ramadan: "2032-01-13", eid: "2032-03-21" },
    2033: { ramadan: "2033-01-02", eid: "2033-03-10" },
    2034: { ramadan: "2034-12-12", eid: "2034-02-28" },
    2035: { ramadan: "2035-12-01", eid: "2035-02-17" }
  };

  var entry = religiousEves[year];
  if (entry) {
    var rEve = parseDate(entry.ramadan);
    holidays.push({
      date: formatDate(rEve),
      name: "Ramazan Bayramı Arefesi",
      is_half_day: true,
      type: "religious"
    });
    for (var rd = 1; rd <= 3; rd++) {
      var rDay = new Date(rEve.getTime());
      rDay.setDate(rDay.getDate() + rd);
      holidays.push({
        date: formatDate(rDay),
        name: "Ramazan Bayramı " + rd + ". Gün",
        is_half_day: false,
        type: "religious"
      });
    }

    var kEve = parseDate(entry.eid);
    holidays.push({
      date: formatDate(kEve),
      name: "Kurban Bayramı Arefesi",
      is_half_day: true,
      type: "religious"
    });
    for (var kd = 1; kd <= 4; kd++) {
      var kDay = new Date(kEve.getTime());
      kDay.setDate(kDay.getDate() + kd);
      holidays.push({
        date: formatDate(kDay),
        name: "Kurban Bayramı " + kd + ". Gün",
        is_half_day: false,
        type: "religious"
      });
    }
  }

  holidays.sort(function(a, b) {
    return a.date < b.date ? -1 : (a.date > b.date ? 1 : 0);
  });

  return holidays;
}

function buildHolidayMap(years, ipcHolidays, monthHolidays) {
  var map = {};
  for (var yIdx = 0; yIdx < years.length; yIdx++) {
    var builtIn = getBuiltInHolidaysForYear(years[yIdx]);
    for (var i = 0; i < builtIn.length; i++) {
      map[builtIn[i].date] = builtIn[i];
    }
  }
  if (ipcHolidays && ipcHolidays.length) {
    for (var j = 0; j < ipcHolidays.length; j++) {
      var ih = ipcHolidays[j];
      if (ih && ih.date) {
        var existing = map[ih.date];
        map[ih.date] = {
          date: ih.date,
          name: ih.name || (existing ? existing.name : ""),
          is_half_day: ih.is_half_day !== undefined ? !!ih.is_half_day : (existing ? !!existing.is_half_day : false),
          type: ih.type || (existing ? existing.type : "national")
        };
      }
    }
  }
  if (monthHolidays && monthHolidays.length) {
    for (var k = 0; k < monthHolidays.length; k++) {
      var mh = monthHolidays[k];
      if (mh && mh.date) {
        var prev = map[mh.date];
        map[mh.date] = {
          date: mh.date,
          name: mh.name || (prev ? prev.name : ""),
          is_half_day: mh.is_half_day !== undefined ? !!mh.is_half_day : (prev ? !!prev.is_half_day : false),
          type: mh.type || (prev ? prev.type : "national")
        };
      }
    }
  }
  return map;
}

function getHolidayForDate(dateStr, ipcHolidays, monthHolidays) {
  if (!dateStr || dateStr.length < 10) return null;
  var year = parseInt(dateStr.substring(0, 4), 10);
  if (isNaN(year)) return null;
  var map = buildHolidayMap([year], ipcHolidays, monthHolidays);
  return map[dateStr] || null;
}

function getUpcomingHolidays(todayStr, ipcHolidays, monthHolidays, filterType) {
  var baseToday = todayStr || todayString();
  var baseYear = parseInt(baseToday.substring(0, 4), 10);
  var map = buildHolidayMap([baseYear, baseYear + 1], ipcHolidays, monthHolidays);

  var result = [];
  var keys = Object.keys(map);
  for (var i = 0; i < keys.length; i++) {
    var h = map[keys[i]];
    if (!h || !h.date) continue;
    var diff = daysBetween(baseToday, h.date);
    if (diff < 0) continue;
    if (filterType && filterType !== "all" && h.type !== filterType) continue;
    result.push({
      date: h.date,
      name: h.name,
      is_half_day: !!h.is_half_day,
      type: h.type || "national",
      daysUntil: diff
    });
  }

  result.sort(function(a, b) {
    return a.date < b.date ? -1 : (a.date > b.date ? 1 : 0);
  });

  return result;
}

function mergeEvents(allEvents, monthEvents) {
  var byId = {};
  var list = [];

  function ingest(arr) {
    if (!arr || !arr.length) return;
    for (var i = 0; i < arr.length; i++) {
      var e = arr[i];
      if (!e || !e.id) continue;
      byId[e.id] = e;
    }
  }

  ingest(monthEvents);
  ingest(allEvents);

  var keys = Object.keys(byId);
  for (var k = 0; k < keys.length; k++) {
    list.push(byId[keys[k]]);
  }
  return list;
}

function sortEventsForDay(events) {
  var copy = events.slice();
  copy.sort(function(a, b) {
    if (!!a.completed !== !!b.completed) return a.completed ? 1 : -1;
    if (!!a.all_day !== !!b.all_day) return a.all_day ? -1 : 1;
    var ta = a.time || "99:99";
    var tb = b.time || "99:99";
    if (ta !== tb) return ta < tb ? -1 : 1;
    return (a.title || "").localeCompare(b.title || "");
  });
  return copy;
}

function buildUpcomingAgenda(allEvents, todayStr) {
  var baseToday = todayStr || todayString();
  var upcoming = [];
  for (var i = 0; i < allEvents.length; i++) {
    var e = allEvents[i];
    if (!e || !e.date || e.completed) continue;
    var diff = daysBetween(baseToday, e.date);
    if (diff < 0) continue;
    upcoming.push({
      event: e,
      date: e.date,
      daysUntil: diff
    });
  }

  upcoming.sort(function(a, b) {
    if (a.date !== b.date) return a.date < b.date ? -1 : 1;
    if (!!a.event.all_day !== !!b.event.all_day) return a.event.all_day ? -1 : 1;
    var ta = a.event.time || "99:99";
    var tb = b.event.time || "99:99";
    if (ta !== tb) return ta < tb ? -1 : 1;
    return (a.event.title || "").localeCompare(b.event.title || "");
  });

  // Flatten into header + event rows for clean ListView rendering
  var rows = [];
  var lastDate = "";
  for (var j = 0; j < upcoming.length; j++) {
    var item = upcoming[j];
    if (item.date !== lastDate) {
      lastDate = item.date;
      var rel = formatRelativeDayLabel(item.date, baseToday);
      var headerLabel = (item.daysUntil <= 1)
        ? (rel.toUpperCase() + " · " + formatTurkishShortDate(item.date).toUpperCase())
        : (formatTurkishDayTitle(item.date).toUpperCase() + " · " + rel.toUpperCase());
      rows.push({
        isHeader: true,
        date: item.date,
        label: headerLabel,
        isToday: item.daysUntil === 0
      });
    }
    rows.push({
      isHeader: false,
      date: item.date,
      daysUntil: item.daysUntil,
      event: item.event
    });
  }

  return rows;
}
