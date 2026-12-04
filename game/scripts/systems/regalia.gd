class_name Regalia
extends RefCounted
## The third secret: "The Drowned Regalia". It rewards a rod 500 % better (6x) than the best
## rod in any shop (the first secret's relic is 200 % better, 3x).
##
##  1. Maren the Tidecaller (on the Trench Platform, far south-west; a notice in Driftwood
##     Village points to her) tells you that the Drowned King's regalia was scattered into five
##     waters. Her riddle for each piece names the water, not the island.
##  2. FISH for them: once you have met Maren, every manual bite in the right water has a
##     HOOK_CHANCE to bring up that piece instead of a fish (auto fishing never does).
##  3. With all five pieces, Maren can forge them into the rod. The rite only works at night
##     (after 19:30, before 5:30): "the tide must be low".
##
## State lives in Game.flags["regalia"] so it is saved with the game.

const PIECES: Array[String] = ["crown", "trident", "seal", "chalice", "pearl"]
const NAMES := {"crown": "Frozen Crown", "trident": "Coral Trident", "seal": "Ember Seal", "chalice": "Bog Chalice", "pearl": "Abyssal Pearl"}
## The water type where each piece can be fished up.
const WATERS := {"crown": "arctic", "trident": "reef", "seal": "ember", "chalice": "swamp", "pearl": "deep"}
const WATER_NAMES := {"arctic": "the frozen northern sea (Frostfin Isle)", "reef": "the warm coral sea (Coral Reef)",
	"ember": "the water around the volcano (Ember Isle)", "swamp": "the drowned forest (Mangrove Bog)", "deep": "the deepest water of all (Trench Platform)"}
const COLORS := {"crown": Color("bfe8ff"), "trident": Color("3ae0c8"), "seal": Color("ff7a3a"), "chalice": Color("8acb5a"), "pearl": Color("c9a8ff")}
const RIDDLES := {
	"crown": "The Crown was lost where the ice never melts and the sky dances in green and violet.",
	"trident": "The Trident rests where the sea is warm and bright and the stone itself sings.",
	"seal": "The Seal sank where fire meets the water and the mountain breathes smoke.",
	"chalice": "The Chalice sleeps in the drowned forest, where roots drink the dark water.",
	"pearl": "The Pearl fell furthest of all, into water so deep that no light reaches it.",
}
const REWARD_ROD := "regalia_rod"

## Chance that a manual bite in the right water brings up a missing piece.
const HOOK_CHANCE := 0.12
## Tests can force the chance (-1 = use HOOK_CHANCE).
static var chance_override := -1.0

const NIGHT_START := 19.5
const NIGHT_END := 5.5


## Maren stands in the middle of the Trench Platform, on the side away from the pier.
static func maren_pos() -> Vector2:
	var home_dir := (Vector2(-20, 100) - Terrain.TRENCH).normalized()
	return Terrain.TRENCH - home_dir * 8.0


## The notice in Driftwood Village that points players to Maren.
const NOTICE_POS := Vector2(-33, 94)


static func _s() -> Dictionary:
	var m: Dictionary = Game.flags.get("regalia", {})
	if m.is_empty():
		m = {"started": false, "pieces": [], "done": false}
		Game.flags["regalia"] = m
	return m


static func started() -> bool:
	return bool(_s()["started"])


static func begin() -> void:
	if not started():
		_s()["started"] = true
		Game.items_changed.emit()


static func has_piece(k: String) -> bool:
	return (_s()["pieces"] as Array).has(k)


static func piece_count() -> int:
	return (_s()["pieces"] as Array).size()


static func all_pieces() -> bool:
	return piece_count() == PIECES.size()


static func done() -> bool:
	return bool(_s()["done"])


static func is_night_now() -> bool:
	var h: float = Clock.hour
	return h >= NIGHT_START or h < NIGHT_END


## Called for every manual bite. Returns the id of the piece brought up ("" = a normal fish).
static func try_hook(water: String, rng: RandomNumberGenerator = null) -> String:
	if not started() or done():
		return ""
	var open: Array = []
	for k in PIECES:
		if WATERS[k] == water and not has_piece(k):
			open.append(k)
	if open.is_empty():
		return ""
	var chance := HOOK_CHANCE if chance_override < 0.0 else chance_override
	var r := rng.randf() if rng else randf()
	if r >= chance:
		return ""
	var k: String = open[0]
	(_s()["pieces"] as Array).append(k)
	Sfx.play("coin")
	var msg := "Something heavy on the line... the %s!" % NAMES[k]
	if all_pieces():
		msg += " You hold all five pieces - bring them to Maren, and come at night."
	Game.notify.emit(msg, "rare")
	Game.items_changed.emit()
	return k


## The forging rite with Maren. Returns {"ok": bool, "text": String}.
static func forge() -> Dictionary:
	if not started():
		return {"ok": false, "text": ""}
	if done():
		return {"ok": true, "text": "The rod has already been forged."}
	if not all_pieces():
		return {"ok": false, "text": "You still need %d more pieces of the regalia." % (PIECES.size() - piece_count())}
	if not is_night_now():
		return {"ok": false, "text": "The tide is too high. Come back when the moon is up (after 19:30), and the rite will work."}
	_s()["done"] = true
	if not Game.owned_rods.has(REWARD_ROD):
		Game.owned_rods.append(REWARD_ROD)
	Game.rod = REWARD_ROD
	Sfx.play("level_up")
	Game.equipment_changed.emit()
	Game.items_changed.emit()
	var msg := "The five pieces melt into one rod: the %s! It is now your rod." % Data.rods[REWARD_ROD].name
	Game.notify.emit(msg, "rare")
	return {"ok": true, "text": msg}


static func world_points() -> Array:
	return [maren_pos(), NOTICE_POS]


## Lines for the journal: [text, done?] per step.
static func journal() -> Array:
	var out: Array = []
	out.append(["Meet Maren the Tidecaller on the Trench Platform (ferry from the village, far south-west).", started()])
	for k in PIECES:
		out.append(["%s: %s" % [NAMES[k], ("found" if has_piece(k) else "fish for it. " + RIDDLES[k])], has_piece(k)])
	out.append(["Bring all five pieces to Maren, at night, for the forging rite.", done()])
	return out
