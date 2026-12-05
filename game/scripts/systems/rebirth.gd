class_name Rebirth
extends RefCounted
## Rebirth: start over with your money and your money upgrades (Fishing Guild upgrades),
## and in return get permanent bonuses that grow with every rebirth:
##   * permanent LUCK    : +50 % per rebirth up to rebirth 20, +100 % per rebirth after that
##                         (rebirth 20 = +1000 %, rebirth 30 = +2000 %)
##   * permanent MONEY   : every fish is worth more: x2 after the first rebirth, climbing to x4
##                         at rebirth 20, and x5 for the last 10 rebirths (21 - 30).
## What you keep: level, perks, rods, charms, baits, permits, fish, collection, mysteries.
## What you lose: money (back to the starting purse) and every money upgrade.
## A rebirth costs a toll that grows with each one (the rest of your money is lost too).

const MAX_REBIRTHS := 30
const MIN_LEVEL := 20
const START_MONEY := 60
const LUCK_STEP := 0.5
const LUCK_STEP_LATE := 1.0
const LATE_FROM := 20          ## rebirths after this one give the bigger luck step and x5 money
const MONEY_MAX := 5.0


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
	return 2.0 + 2.0 * float(n - 1) / float(LATE_FROM - 1)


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
	Game.money = START_MONEY
	Game.money_changed.emit(Game.money)
	Game.upgrades = {}
	# fewer charm slots now: the extra worn charms go back to your collection
	if Game.charms_equipped.size() > Game.charm_slots():
		Game.charms_equipped = Game.charms_equipped.slice(0, Game.charm_slots())
	_trim_facilities()
	Sfx.play("level_up")
	Game.notify.emit("REBIRTH %d! Luck +%d%%, fish worth x%s. Your money and upgrades are gone." % [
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
