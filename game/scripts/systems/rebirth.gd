class_name Rebirth
extends RefCounted
## Rebirth: pay a toll and give up your money upgrades (Fishing Guild upgrades),
## and in return get permanent bonuses that grow with every rebirth:
##   * permanent LUCK    : +250 % per rebirth up to rebirth 20, +300 % per rebirth after that
##                         (rebirth 20 = +5000 %, rebirth 30 = +8000 %)
##   * permanent MONEY   : every fish is worth more: x4 after the first rebirth, climbing to x8
##                         at rebirth 20, and x10 for the last 10 rebirths (21 - 30).
## What you keep: level, perks, rods, charms, baits, permits, fish, collection, mysteries.
## What you lose: the toll (only that much money) and every money upgrade.
## The toll grows with each rebirth; the rest of your money stays yours.

const MAX_REBIRTHS := 30
const MIN_LEVEL := 20
const START_MONEY := 60
const LUCK_STEP := 2.5
const LUCK_STEP_LATE := 3.0
const LATE_FROM := 20          ## rebirths after this one give the bigger luck step and the top money multiplier
const MONEY_MAX := 10.0


## Permanent luck from `n` rebirths (1.0 = 100 %).
static func luck_for(n: int) -> float:
	var a := mini(n, LATE_FROM)
	var b := maxi(0, n - LATE_FROM)
	return LUCK_STEP * float(a) + LUCK_STEP_LATE * float(b)


## Fish value multiplier after `n` rebirths.
static func money_mult_for(n: int) -> float:
	if n <= 0:
		return 1.0
	if n > LATE_FROM:
		return MONEY_MAX
	return 4.0 + 4.0 * float(n - 1) / float(LATE_FROM - 1)


## Money it costs to be reborn when you already have `n` rebirths.
static func toll_for(n: int) -> int:
	return int(round(200000.0 * pow(float(n + 1), 1.7)))


static func count() -> int:
	return Game.rebirths


static func luck() -> float:
	return luck_for(Game.rebirths)


static func money_mult() -> float:
	return money_mult_for(Game.rebirths)


static func toll() -> int:
	return toll_for(Game.rebirths)


## "" if a rebirth is possible now, otherwise why not.
static func blocked_reason() -> String:
	if Game.rebirths >= MAX_REBIRTHS:
		return "You have reached the maximum of %d rebirths." % MAX_REBIRTHS
	if Game.level < MIN_LEVEL:
		return "Reach level %d first (you are level %d)." % [MIN_LEVEL, Game.level]
	if Game.money < toll():
		return "You need %s for the rebirth toll (you have %s)." % [Util.money(toll()), Util.money(Game.money)]
	return ""


## Does the rebirth. Returns true on success.
static func perform() -> bool:
	var why := blocked_reason()
	if why != "":
		Game.notify.emit(why, "bad")
		Sfx.play("error")
		return false
	Game.rebirths += 1
	Game.money = maxi(Game.money - toll_for(Game.rebirths - 1), 0)
	Game.money_changed.emit(Game.money)
	Game.upgrades = {}
	# fewer charm slots now: the extra worn charms go back to your collection
	if Game.charms_equipped.size() > Game.charm_slots():
		Game.charms_equipped = Game.charms_equipped.slice(0, Game.charm_slots())
	_trim_facilities()
	Sfx.play("level_up")
	Game.notify.emit("REBIRTH %d! Luck +%d%%, fish worth x%s. The toll was paid and your upgrades are gone." % [
		Game.rebirths, int(round(luck() * 100.0)), _fmt(money_mult())], "rare")
	Game.inventory_changed.emit()
	Game.equipment_changed.emit()
	Game.items_changed.emit()
	return true


## Tanks and factory lines that came from upgrades disappear again when they are empty.
## One that still holds fish / a running job stays until you have emptied it.
static func _trim_facilities() -> void:
	while Game.tanks.size() > Hatchery.tank_count() and (Game.tanks.back()["fish"] as Array).is_empty():
		Game.tanks.pop_back()
	while Game.factory_lines.size() > Factory.line_count() and (Game.factory_lines.back().get("job", {}) as Dictionary).is_empty():
		Game.factory_lines.pop_back()
	Hatchery.ensure_tanks()
	Factory.ensure_lines()


static func _fmt(x: float) -> String:
	return "%d" % int(x) if is_equal_approx(x, round(x)) else "%.2f" % x
