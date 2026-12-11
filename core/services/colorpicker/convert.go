package colorpicker

import (
	"fmt"
	"math"
	"strconv"
	"strings"
	"time"
)

// NormalizeFormat validates and normalizes a format name to one of hex|rgb|hsl|oklch.
func NormalizeFormat(raw string) string {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "rgb":
		return "rgb"
	case "hsl":
		return "hsl"
	case "oklch":
		return "oklch"
	default:
		return "hex"
	}
}

// ParseHex parses a #RRGGBB (or RRGGBB) hex string into RGB byte channels.
func ParseHex(raw string) (uint8, uint8, uint8, error) {
	s := strings.TrimSpace(raw)
	s = strings.TrimPrefix(s, "#")
	if len(s) != 6 {
		return 0, 0, 0, fmt.Errorf("geçersiz hex renk kodu: %q", raw)
	}
	v, err := strconv.ParseUint(s, 16, 32)
	if err != nil {
		return 0, 0, 0, fmt.Errorf("hex ayrıştırma hatası (%q): %w", raw, err)
	}
	r := uint8((v >> 16) & 0xFF)
	g := uint8((v >> 8) & 0xFF)
	b := uint8(v & 0xFF)
	return r, g, b, nil
}

// CanonicalHex returns uppercase #RRGGBB for case-insensitive deduplication/lookup.
func CanonicalHex(raw string) string {
	r, g, b, err := ParseHex(raw)
	if err != nil {
		return strings.ToUpper(strings.TrimSpace(raw))
	}
	return fmt.Sprintf("#%02X%02X%02X", r, g, b)
}

// FormatHex formats RGB channels into #RRGGBB or #rrggbb.
func FormatHex(r, g, b uint8, lowercase bool) string {
	if lowercase {
		return fmt.Sprintf("#%02x%02x%02x", r, g, b)
	}
	return fmt.Sprintf("#%02X%02X%02X", r, g, b)
}

// FormatRGB formats RGB channels as CSS rgb(R, G, B).
func FormatRGB(r, g, b uint8) string {
	return fmt.Sprintf("rgb(%d, %d, %d)", r, g, b)
}

// FormatHSL converts sRGB bytes to CSS hsl(H, S%, L%).
func FormatHSL(r, g, b uint8) string {
	rf := float64(r) / 255.0
	gf := float64(g) / 255.0
	bf := float64(b) / 255.0

	maxVal := math.Max(rf, math.Max(gf, bf))
	minVal := math.Min(rf, math.Min(gf, bf))
	delta := maxVal - minVal

	l := (maxVal + minVal) / 2.0
	var h, s float64

	if delta > 1e-7 {
		if l < 0.5 {
			s = delta / (maxVal + minVal)
		} else {
			s = delta / (2.0 - maxVal - minVal)
		}

		switch maxVal {
		case rf:
			h = (gf - bf) / delta
			if gf < bf {
				h += 6.0
			}
		case gf:
			h = (bf-rf)/delta + 2.0
		default:
			h = (rf-gf)/delta + 4.0
		}
		h *= 60.0
	}

	hi := int(math.Round(h)) % 360
	if hi < 0 {
		hi += 360
	}
	si := int(math.Round(s * 100.0))
	li := int(math.Round(l * 100.0))

	return fmt.Sprintf("hsl(%d, %d%%, %d%%)", hi, si, li)
}

func srgbToLinear(c float64) float64 {
	if c <= 0.04045 {
		return c / 12.92
	}
	return math.Pow((c+0.055)/1.055, 2.4)
}

// FormatOKLCH converts sRGB bytes to CSS Color 4 oklch(L C H) using Björn Ottosson's OKLab matrices.
func FormatOKLCH(r, g, b uint8) string {
	rl := srgbToLinear(float64(r) / 255.0)
	gl := srgbToLinear(float64(g) / 255.0)
	bl := srgbToLinear(float64(b) / 255.0)

	l := 0.4122214708*rl + 0.5363325363*gl + 0.0514459929*bl
	m := 0.2119034982*rl + 0.6806995451*gl + 0.1073969566*bl
	s := 0.0883024619*rl + 0.2817188376*gl + 0.6299787005*bl

	l_ := math.Cbrt(l)
	m_ := math.Cbrt(m)
	s_ := math.Cbrt(s)

	L := 0.2104542553*l_ + 0.7936177850*m_ - 0.0040720468*s_
	a := 1.9779984951*l_ - 2.4285922050*m_ + 0.4505937099*s_
	bLab := 0.0259040371*l_ + 0.7827717662*m_ - 0.8086757660*s_

	C := math.Sqrt(a*a + bLab*bLab)
	var H float64
	if C < 0.0001 {
		C = 0
		H = 0
	} else {
		H = math.Atan2(bLab, a) * 180.0 / math.Pi
		if H < 0 {
			H += 360.0
		}
	}

	if L < 0 {
		L = 0
	} else if L > 1 {
		L = 1
	}

	return fmt.Sprintf("oklch(%.3f %.3f %.1f)", L, C, H)
}

// BuildColorEntry constructs a complete ColorEntry from RGB channels.
func BuildColorEntry(r, g, b uint8, lowercaseHex bool, favorite bool, ts int64) ColorEntry {
	if ts == 0 {
		ts = time.Now().UnixMilli()
	}
	return ColorEntry{
		ID:        fmt.Sprintf("clr_%d", ts),
		Hex:       FormatHex(r, g, b, lowercaseHex),
		RGB:       FormatRGB(r, g, b),
		HSL:       FormatHSL(r, g, b),
		OKLCH:     FormatOKLCH(r, g, b),
		R:         r,
		G:         g,
		B:         b,
		Timestamp: ts,
		Favorite:  favorite,
	}
}

// FormatValue returns the formatted string for the requested format on an entry.
func (e ColorEntry) FormatValue(format string) string {
	switch NormalizeFormat(format) {
	case "rgb":
		return e.RGB
	case "hsl":
		return e.HSL
	case "oklch":
		return e.OKLCH
	default:
		return e.Hex
	}
}

// SecondaryValue returns a complementary format string for notification subtitles.
func (e ColorEntry) SecondaryValue(primaryFormat string) string {
	if NormalizeFormat(primaryFormat) == "hex" {
		return e.RGB
	}
	return e.Hex
}
