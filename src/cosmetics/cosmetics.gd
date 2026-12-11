extends RefCounted
## Everything a player can own and show off: hats and sprays. Purely for show;
## nothing here changes how anyone plays. What a player owns and wears is kept
## in Prefs on their own machine and earned from loot drops (see loot_drop.gd).

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }
const RARITY_NAMES: Array[String] = ["COMMON", "RARE", "EPIC", "LEGENDARY"]
const RARITY_COLORS: Array[Color] = [Color("c9ced9"), Color("5eecff"), Color("b89cff"), Color("ffce5e")]
const RARITY_WEIGHTS: Array[int] = [60, 28, 10, 2]

## id -> [name, rarity]. Models are objects named Hat_<id> in art/cosmetics/hats.glb.
const HATS := {
	"cap": ["BASEBALL CAP", Rarity.COMMON], "beanie": ["BEANIE", Rarity.COMMON], "party": ["PARTY HAT", Rarity.COMMON],
	"hardhat": ["HARD HAT", Rarity.COMMON], "chef": ["CHEF'S TOQUE", Rarity.COMMON], "headmirror": ["HEAD MIRROR", Rarity.COMMON],
	"cone": ["TRAFFIC CONE", Rarity.COMMON], "mortarboard": ["MORTARBOARD", Rarity.COMMON],
	"tophat": ["TOP HAT", Rarity.RARE], "cowboy": ["COWBOY HAT", Rarity.RARE], "propeller": ["PROPELLER CAP", Rarity.RARE],
	"viking": ["VIKING HELMET", Rarity.RARE], "eyeshade": ["EYESHADE", Rarity.RARE],
	"goggles": ["GOGGLES", Rarity.RARE], "sombrero": ["SOMBRERO", Rarity.RARE],
	"wizard": ["WIZARD HAT", Rarity.EPIC], "antlers": ["ANTLERS", Rarity.EPIC], "egg": ["FRIED EGG", Rarity.EPIC],
	"crown": ["CROWN", Rarity.LEGENDARY], "halo": ["HALO", Rarity.LEGENDARY], "phoropter": ["PHOROPTER", Rarity.LEGENDARY],
	"thirdeye": ["THIRD EYE", Rarity.LEGENDARY],
}
## id -> [name, rarity, file under res://art/sprays/]. Those under staff/ are
## pictures of people at the company: kept out of the public source, and simply
## absent from a build made without them.
const SPRAYS := {
	"wordmark": ["EYEBOT WORDMARK", Rarity.COMMON, "wordmark.png"], "snellen": ["SNELLEN CHART", Rarity.COMMON, "snellen.png"],
	"badge": ["EYEBOT BADGE", Rarity.COMMON, "eyebot_badge.png"], "diagram": ["SCAN KIOSK", Rarity.COMMON, "kiosk_diagram.png"],
	"eyeshot": ["THE EYE-SHOT", Rarity.COMMON, "eyeshot.png"], "blink": ["BLINK", Rarity.COMMON, "blink.png"],
	"hardware": ["HENRY NEEDS YOU", Rarity.COMMON, "staff/hardware.png"],
	"tumbling": ["TUMBLING E", Rarity.COMMON, "tumbling.png"], "amsler": ["AMSLER GRID", Rarity.COMMON, "amsler.png"],
	"landolt": ["LANDOLT C", Rarity.RARE, "landolt.png"], "plate": ["PLATE TWENTY", Rarity.EPIC, "plate.png"],
	"twenty": ["20/20 OR NOTHING", Rarity.RARE, "twenty.png"], "handle": ["HANDLE WITH CAR", Rarity.RARE, "handle.png"],
	"photo": ["S1+ IN PERSON", Rarity.RARE, "kiosk_photo.png"], "scangirl": ["SCAN IN PROGRESS", Rarity.RARE, "staff/scangirl.png"],
	"engineer": ["THE ENGINEER", Rarity.EPIC, "staff/engineer.png"], "optician": ["THE OPTICIAN", Rarity.EPIC, "staff/optician.png"],
	"founder": ["THE FOUNDER", Rarity.LEGENDARY, "staff/founder.png"],
}
## What everyone has from the start.
const STARTERS: Array[String] = ["hat:cap", "hat:beanie", "spray:wordmark", "spray:snellen", "spray:eyeshot"]
const HAT_FILE := "res://art/cosmetics/hats.glb"

static var _hat_scene: PackedScene


static func clean_hat(raw: String) -> String:
	return raw if HATS.has(raw) else ""


static func spray_path(id: String) -> String:
	return "res://art/sprays/" + str(SPRAYS[id][2]) if SPRAYS.has(id) else ""


## True if this build has the picture for that spray.
static func has_spray(id: String) -> bool:
	return SPRAYS.has(id) and ResourceLoader.exists(spray_path(id))


static func clean_spray(raw: String) -> String:
	return raw if has_spray(raw) else "wordmark"


static func spray_texture(id: String) -> Texture2D:
	return load(spray_path(clean_spray(id))) as Texture2D


## A fresh copy of one hat, origin on the crown of the head, or null.
static func make_hat(id: String) -> Node3D:
	if not HATS.has(id):
		return null
	if _hat_scene == null:
		_hat_scene = load(HAT_FILE)
	var all := _hat_scene.instantiate()
	var found := all.find_child("Hat_" + id, true, false) as Node3D
	if found != null:
		found.get_parent().remove_child(found)
		found.transform = Transform3D.IDENTITY
	all.free()
	return found


## Every item id ("hat:crown", "spray:blink") this build can award.
static func all_items() -> Array[String]:
	var out: Array[String] = []
	for id: String in HATS:
		out.append("hat:" + id)
	for id: String in SPRAYS:
		if has_spray(id):
			out.append("spray:" + id)
	return out


static func item_name(item: String) -> String:
	var id := item.get_slice(":", 1)
	return str(HATS[id][0]) if item.begins_with("hat:") and HATS.has(id) else (str(SPRAYS[id][0]) if SPRAYS.has(id) else id)


static func item_rarity(item: String) -> int:
	var id := item.get_slice(":", 1)
	return int(HATS[id][1]) if item.begins_with("hat:") and HATS.has(id) else (int(SPRAYS[id][1]) if SPRAYS.has(id) else 0)


## One thing the player does not own yet, rarer things less often; "" if they own it all.
static func roll(owned: Array) -> String:
	var pool: Array[String] = []
	var weights: Array[int] = []
	var total := 0
	for item: String in all_items():
		if not owned.has(item):
			pool.append(item)
			weights.append(RARITY_WEIGHTS[item_rarity(item)])
			total += weights[-1]
	if pool.is_empty():
		return ""
	var pick := randi() % total
	for i in pool.size():
		pick -= weights[i]
		if pick < 0:
			return pool[i]
	return pool[-1]
