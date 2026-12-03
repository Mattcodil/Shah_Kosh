## qajar_shahs.gd
## The seven Qajar shahs the player can pick. Only the LOOK changes here:
## robe colour, crown, beard, moustache and sidearm. Rules, stats and duel HP
## are the same for every shah. The chosen shah is drawn on the player's own
## king (the side chosen as "mine"); the opposing army keeps its normal look.
class_name QajarShahs
extends RefCounted

const COUNT := 7

## Which colour the local player controls. Set by GameController when pieces
## are spawned, so QajarFigure knows whose king gets the chosen shah.
static var player_is_white: bool = true

## Persian names and reign years, for the picker.
static func label(id: int) -> String:
	var names := [
		"آقا محمدخان  (۱۷۹۶–۱۷۹۷)",
		"فتحعلی‌شاه  (۱۷۹۷–۱۸۳۴)",
		"محمدشاه  (۱۸۳۴–۱۸۴۸)",
		"ناصرالدین‌شاه  (۱۸۴۸–۱۸۹۶)",
		"مظفرالدین‌شاه  (۱۸۹۶–۱۹۰۷)",
		"محمدعلی‌شاه  (۱۹۰۷–۱۹۰۹)",
		"احمدشاه  (۱۹۰۹–۱۹۲۵)",
	]
	return names[clampi(id, 0, COUNT - 1)]

## Look definition for one shah.
##   robe      main coat colour
##   crown     "kiani" | "jewelled" | "kolah" | "diadem" | "kepi"
##   beard     0 none, 1 full, 2 long, 3 short
##   moustache whether the face gets the curled Qajar moustache
##   weapon    "sword" | "pistol"
##   gem       jewel colour on the crown (where the crown has jewels)
static func look(id: int) -> Dictionary:
	match clampi(id, 0, COUNT - 1):
		0: return {"robe": Color(0.42, 0.05, 0.06), "crown": "kiani",    "beard": 1, "moustache": true,  "weapon": "sword",  "gem": Color(0.85, 0.12, 0.15)}
		1: return {"robe": Color(0.05, 0.36, 0.22), "crown": "jewelled", "beard": 2, "moustache": true,  "weapon": "sword",  "gem": Color(0.20, 0.85, 0.45)}
		2: return {"robe": Color(0.10, 0.18, 0.45), "crown": "kolah",    "beard": 3, "moustache": true,  "weapon": "pistol", "gem": Color(0.90, 0.75, 0.20)}
		3: return {"robe": Color(0.88, 0.84, 0.70), "crown": "diadem",   "beard": 0, "moustache": true,  "weapon": "sword",  "gem": Color(0.85, 0.93, 1.00)}
		4: return {"robe": Color(0.36, 0.10, 0.30), "crown": "kolah",    "beard": 0, "moustache": true,  "weapon": "pistol", "gem": Color(0.90, 0.75, 0.20)}
		5: return {"robe": Color(0.08, 0.10, 0.18), "crown": "kepi",     "beard": 0, "moustache": true,  "weapon": "pistol", "gem": Color(0.90, 0.75, 0.20)}
		_: return {"robe": Color(0.55, 0.50, 0.36), "crown": "kepi",     "beard": 0, "moustache": false, "weapon": "pistol", "gem": Color(0.90, 0.75, 0.20)}

## The shah chosen in the settings (saved in CameraConfig).
static func selected() -> int:
	var cfg: Node = Engine.get_main_loop().root.get_node_or_null("CameraConfig") if Engine.get_main_loop() is SceneTree else null
	var v: int = int(cfg.get("shah")) if cfg != null else 0
	v = clampi(v, 0, COUNT - 1)
	# A shah that has not been bought yet falls back to the free one.
	return v if ShopWallet.is_shah_unlocked(v) else 0
