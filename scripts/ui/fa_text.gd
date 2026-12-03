## fa_text.gd
## Persian text helpers: digits, algebraic notation and fixed UI words, so the
## whole game reads as Persian instead of mixing scripts.

class_name FaText
extends RefCounted

const _DIG := ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]
const FILES := {"a": "الف", "b": "ب", "c": "ج", "d": "د", "e": "ه", "f": "و", "g": "ز", "h": "ح"}
const PIECES := {"K": "ش", "Q": "و", "R": "ر", "B": "ف", "N": "ا"}   # شاه، وزیر، رخ، فیل، اسب

## Replaces 0-9 with Persian digits (and the decimal point / percent sign).
static func digits(s: Variant) -> String:
	var t := str(s)
	var out := ""
	for ch in t:
		var c := String(ch)
		if c >= "0" and c <= "9":
			out += _DIG[int(c)]
		elif c == "%":
			out += "٪"
		else:
			out += c
	return out

## Turns "1.5" into "۱٫۵".
static func decimal(s: Variant) -> String:
	return digits(str(s).replace(".", "٫"))

## Algebraic move text ("Nf3", "exd5", "O-O", "e8=Q+") → Persian letters and digits.
static func notation(san: String) -> String:
	if san.begins_with("O-O"):
		return digits(san.replace("O", "۰"))
	var out := ""
	var i := 0
	var n := san.length()
	while i < n:
		var c := san.substr(i, 1)
		if i == 0 and PIECES.has(c):
			out += String(PIECES[c])
		elif FILES.has(c):
			out += String(FILES[c])
		elif c == "x":
			out += "×"
		elif c == "=" and i + 1 < n and PIECES.has(san.substr(i + 1, 1)):
			out += "=" + String(PIECES[san.substr(i + 1, 1)])
			i += 1
		elif c == " ":
			out += " "
		else:
			out += c
		i += 1
	return digits(out.replace("e.p.", "(عبوری)"))

## Persian name for the computer opponent and its strength levels.
const AI_NAME := "رایانه"
static func ai_level(level: int) -> String:
	match level:
		1: return "مبتدی"
		2: return "چالشگر"
		3: return "استاد"
	return ""
