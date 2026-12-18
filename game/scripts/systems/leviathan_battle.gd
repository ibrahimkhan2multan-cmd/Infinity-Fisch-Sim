class_name LeviathanBattle
extends RefCounted
## The fight against the Abyssal Leviathan (Atlantis, Abyssal Throne). Pure game logic, no
## nodes, so it is fully testable: PanelBattle only draws it and forwards the three buttons.
##
## * STRIKE: tap while the sweeping marker is in the glowing zone. Centre = PERFECT (x2),
##   inside the zone = GOOD, outside = MISS (you are stunned for half a second).
## * BRACE: the Leviathan winds up an attack (a telegraph ring); brace within the last 0.9 s
##   to block it. A block makes your next strike 50% stronger.
## * PEARL BURST: spend 20 pearls for an instant blow of 10% of its health (3 per fight).
## * Your STRENGTH (rod luck, level, Harpoon Mastery) decides damage; resilience and Barnacle
##   Plating decide your line (health); control widens the zone. The Leviathan enrages with time,
##   so a weak build runs out of line or time however well it plays.

const MARKER_SPEED := 1.7
const STRIKE_CD := 0.45
const MISS_STUN := 0.5
const BRACE_TIME := 0.9
const BRACE_CD := 1.0
const COUNTER_BONUS := 1.5
const ENRAGE_GRACE := 50.0
const BURST_COST := 20
const BURST_FRACTION := 0.10
const BURST_MAX := 3
const ATTACK_GAP := [3.6, 2.9, 2.2]
const TELEGRAPH := [1.2, 1.0, 0.8]
const PHASE_DMG := [1.0, 1.15, 1.3]

var tier := 1
var boss_name := ""
var boss_max := 1.0
var boss_hp := 1.0
var line_max := 100.0
var line := 100.0
var power := 30.0
var zone_half := 0.15
var time := 0.0
var marker := 0.0
var marker_dir := 1.0
var strike_cd := 0.0
var stun := 0.0
var brace_left := 0.0
var brace_cd := 0.0
var counter := false
var attack_timer := 4.5
var tele_left := 0.0
var tele_dmg := 0.0
var bursts := 0
var result := ""            ## "", "won" or "lost"
var message := "The Leviathan rises!"
var last_hit := ""          ## "perfect", "good", "miss" - what your last strike did
var hit_flash := 0.0        ## seconds left of the hit flash (for the screen)
var hurt_flash := 0.0
var _enrage := 110.0
var _dmg := 16.0


## The strength of your build, from your real gear (see the class comment).
static func current_power() -> float:
	var luck := maxf(Game.fishing_stat("luck"), 0.0)
	return 22.0 * (1.0 + 0.45 * log(1.0 + luck)) * (1.0 + float(Game.level) / 100.0) * (1.0 + 0.15 * float(Atlantis.relic_rank("harpoon")))


static func current_line() -> float:
	return 100.0 * (1.0 + 0.6 * Game.fishing_stat("resilience")) * (1.0 + 0.15 * float(Atlantis.relic_rank("plating")))


static func current_zone() -> float:
	return 0.12 + 0.10 * Game.fishing_stat("control")


## A fight with your current gear.
static func start(p_tier: int) -> LeviathanBattle:
	return make(p_tier, current_power(), current_line(), current_zone())


## A fight with the given numbers (used by the tests).
static func make(p_tier: int, p_power: float, p_line: float, p_zone: float) -> LeviathanBattle:
	var b := LeviathanBattle.new()
	var t: Dictionary = Atlantis.TIERS[clampi(p_tier, 1, 3) - 1]
	b.tier = clampi(p_tier, 1, 3)
	b.boss_name = t["name"]
	b.boss_max = float(t["hp"])
	b.boss_hp = b.boss_max
	b._dmg = float(t["dmg"])
	b._enrage = float(t["enrage"])
	b.power = p_power
	b.line_max = p_line
	b.line = p_line
	b.zone_half = p_zone
	return b


func phase() -> int:
	var f := boss_hp / boss_max
	if f > 0.66:
		return 1
	if f > 0.33:
		return 2
	return 3


func perfect_half() -> float:
	return zone_half * 0.5


func enrage_mult() -> float:
	return 1.0 + maxf(0.0, time - _enrage) / 15.0


func time_left() -> float:
	return maxf(0.0, _enrage + ENRAGE_GRACE - time)


func in_zone() -> bool:
	return absf(marker - 0.5) <= zone_half


func telegraphing() -> bool:
	return tele_left > 0.0


func finished() -> bool:
	return result != ""


func tick(dt: float) -> void:
	if result != "":
		return
	time += dt
	hit_flash = maxf(0.0, hit_flash - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)
	strike_cd = maxf(0.0, strike_cd - dt)
	stun = maxf(0.0, stun - dt)
	brace_left = maxf(0.0, brace_left - dt)
	brace_cd = maxf(0.0, brace_cd - dt)
	marker += marker_dir * MARKER_SPEED * dt
	if marker >= 1.0:
		marker = 2.0 - marker
		marker_dir = -1.0
	elif marker <= 0.0:
		marker = -marker
		marker_dir = 1.0
	marker = clampf(marker, 0.0, 1.0)
	var ph := phase() - 1
	if tele_left > 0.0:
		tele_left -= dt
		if tele_left <= 0.0:
			_land_attack()
	else:
		attack_timer -= dt
		if attack_timer <= 0.0:
			tele_left = TELEGRAPH[ph]
			tele_dmg = _dmg * PHASE_DMG[ph] * enrage_mult()
			message = "The Leviathan winds up... BRACE!"
	if result == "" and time >= _enrage + ENRAGE_GRACE:
		result = "lost"
		message = "The Leviathan dives into the dark. You ran out of time."


func _land_attack() -> void:
	var ph := phase() - 1
	attack_timer = ATTACK_GAP[ph]
	tele_left = 0.0
	if brace_left > 0.0:
		counter = true
		message = "Blocked! Your next strike is stronger."
		return
	line -= tele_dmg
	hurt_flash = 0.35
	message = "The Leviathan hits you for %d!" % int(round(tele_dmg))
	if line <= 0.0:
		line = 0.0
		result = "lost"
		message = "Your line snaps. The Leviathan wins this round."


## Returns "perfect", "good", "miss" or "" (ignored: cooling down, stunned or the fight is over).
func strike() -> String:
	if result != "" or strike_cd > 0.0 or stun > 0.0:
		return ""
	strike_cd = STRIKE_CD
	var off := absf(marker - 0.5)
	var mult := 0.0
	if off <= perfect_half():
		last_hit = "perfect"
		mult = 2.0
	elif off <= zone_half:
		last_hit = "good"
		mult = 1.0
	else:
		last_hit = "miss"
		stun = MISS_STUN
		message = "Missed! You slip on the wet stone."
		return "miss"
	if counter:
		mult *= COUNTER_BONUS
		counter = false
	_hurt(power * mult)
	message = "%s strike for %d!" % [last_hit.capitalize(), int(round(power * mult))]
	return last_hit


func brace() -> bool:
	if result != "" or brace_cd > 0.0:
		return false
	brace_left = BRACE_TIME
	brace_cd = BRACE_CD
	return true


## Pearl burst: costs pearls from your purse. Returns whether it fired.
func burst() -> bool:
	if result != "" or bursts >= BURST_MAX:
		return false
	if not Atlantis.spend_pearls(BURST_COST):
		message = "A pearl burst needs %d pearls." % BURST_COST
		return false
	bursts += 1
	_hurt(boss_max * BURST_FRACTION)
	message = "PEARL BURST! %d damage." % int(round(boss_max * BURST_FRACTION))
	return true


func _hurt(d: float) -> void:
	boss_hp = maxf(0.0, boss_hp - d)
	hit_flash = 0.25
	if boss_hp <= 0.0:
		result = "won"
		message = "The %s sinks into the abyss. You won!" % boss_name
