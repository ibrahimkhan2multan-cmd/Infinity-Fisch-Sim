class_name CatchCinematic
extends CanvasLayer
## Full-screen cinematic for every catch past Legendary (Mythic, Celestial, Divine, Cosmic).
## Each tier has its own look: a crimson lightning storm, a starry aurora sky, a descending
## column of golden light and a swirling galaxy with a black hole. They all follow the same
## beats - a build-up where the fish is only a dark silhouette, a flash, and the reveal of the
## fish with its name, size and value. A Skip button is on screen the whole time.
##
## Drawn entirely in code (no art files). The game keeps running behind it, but touch input
## and movement are disabled while it plays.

signal finished(skipped: bool)

## rarity -> look and timing. "reveal" is the second the flash happens.
const STYLES := {
	5: {"key": "mythic", "dur": 6.5, "reveal": 3.3, "bg": Color("16050b"), "a": Color("ff3a4d"), "b": Color("ffb02e"),
		"banner": "M Y T H I C", "teaser": "Something enormous stirs below..."},
	6: {"key": "celestial", "dur": 7.5, "reveal": 3.8, "bg": Color("030a1e"), "a": Color("4ad8ff"), "b": Color("b58aff"),
		"banner": "C E L E S T I A L", "teaser": "The sky bends toward your line..."},
	7: {"key": "divine", "dur": 8.5, "reveal": 4.4, "bg": Color("140f03"), "a": Color("ffe27a"), "b": Color("ffffff"),
		"banner": "D I V I N E", "teaser": "The water falls silent. Light gathers..."},
	8: {"key": "cosmic", "dur": 10.0, "reveal": 5.4, "bg": Color("02020b"), "a": Color("e070ff"), "b": Color("4affd0"),
		"banner": "C O S M I C", "teaser": "Reality tears at the edges..."},
}
const FADE_OUT := 0.35

static var _vignette: GradientTexture2D = null

var fish: Dictionary = {}
var species: DataTypes.FishSpecies
var tier := 5
var is_new := false
var style: Dictionary = {}
var elapsed := 0.0
var revealed := false
var skipped := false
var closing := -1.0         ## >= 0 while fading out
var skip_button: Button

var _root: Control
var _stage: Control
var _front: Control
var _icon: FishIcon
var _texts: VBoxContainer
var _l_banner: Label
var _l_name: Label
var _l_info: Label
var _l_new: Label
var _l_hint: Label
var _l_teaser: Label
var _parts: Array[Dictionary] = []
var _flash := 0.0
var _shake := 0.0
var _sz := Vector2(1280, 720)
var _touch: Node
var _player: Node
var _restore_input := false


static func make(f: Dictionary, p_is_new: bool) -> CatchCinematic:
	var c := CatchCinematic.new()
	c.fish = f
	c.is_new = p_is_new
	c.species = Data.fish[f["sp"]]
	c.tier = clampi(c.species.rarity, Util.CINEMATIC_MIN_RARITY, 8)
	c.style = STYLES[c.tier]
	return c


func is_playing() -> bool:
	return not skipped and closing < 0.0


## Disables touch input and movement while the cinematic plays, and gives it back afterwards.
func lock_input(touch: Node, player: Node) -> void:
	_touch = touch
	_player = player
	_restore_input = true
	if _touch != null:
		_touch.enabled = false
	if _player != null:
		_player.movement_enabled = false


func _unlock_input() -> void:
	if not _restore_input:
		return
	_restore_input = false
	if _touch != null and is_instance_valid(_touch):
		_touch.enabled = true
	if _player != null and is_instance_valid(_player):
		_player.movement_enabled = true


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UI.theme()
	_root.gui_input.connect(_on_root_input)
	add_child(_root)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	_root.add_child(_stage)
	_icon = FishIcon.new()
	_icon.size = Vector2(560, 300)
	_icon.pivot_offset = _icon.size * 0.5
	_icon.show_fish(fish)
	_icon.modulate = Color(0, 0, 0, 0)
	_stage.add_child(_icon)
	_texts = VBoxContainer.new()
	_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_texts.add_theme_constant_override("separation", 6)
	_root.add_child(_texts)
	var col: Color = style["a"]
	_l_banner = UI.label(str(style["banner"]), 46, col.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER)
	_l_name = UI.label(FishLogic.display_name(fish), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_l_info = UI.label("%s - %s - worth %s" % [Util.rarity_name(species.rarity), Util.weight_text(float(fish["w"])),
		Util.money(FishLogic.fish_value(fish))], 26, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_l_new = UI.label("NEW SPECIES!" if is_new else "", 28, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER)
	_l_hint = UI.label("Tap anywhere to continue", 22, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for l: Label in [_l_banner, _l_name, _l_info, _l_new, _l_hint]:
		l.modulate.a = 0.0
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 8)
		_texts.add_child(l)
	_l_teaser = UI.label(str(style["teaser"]), 32, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	_l_teaser.modulate.a = 0.0
	_l_teaser.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_l_teaser.add_theme_constant_override("outline_size", 8)
	_root.add_child(_l_teaser)
	_front = Control.new()
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	_root.add_child(_front)
	skip_button = UI.button("Skip  >>", skip, true, Vector2(230, 84), Color.TRANSPARENT)
	skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.offset_left = -260.0
	skip_button.offset_top = -120.0
	skip_button.offset_right = -24.0
	skip_button.offset_bottom = -24.0
	skip_button.add_theme_stylebox_override("normal", UI.style(Color(0, 0, 0, 0.55), 16, 3, Color(1, 1, 1, 0.85), 16))
	skip_button.add_theme_stylebox_override("pressed", UI.style(Color(1, 1, 1, 0.25), 16, 3, Color.WHITE, 16))
	skip_button.add_theme_stylebox_override("hover", UI.style(Color(0, 0, 0, 0.7), 16, 3, Color.WHITE, 16))
	skip_button.add_theme_font_size_override("font_size", 30)
	_root.add_child(skip_button)
	Sfx.play("cine_rise", 0.8, 1.0 if tier < 8 else 0.85)


func _on_root_input(event: InputEvent) -> void:
	if not revealed or elapsed < float(style["reveal"]) + 1.4:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		skip()


## Ends the cinematic now (before the reveal this still lets the normal catch card show).
func skip() -> void:
	if closing >= 0.0:
		return
	skipped = true
	closing = 0.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)    # a hitching frame must never skip the reveal
	_sz = get_viewport().get_visible_rect().size
	if closing >= 0.0:
		closing += delta
		_root.modulate.a = clampf(1.0 - closing / FADE_OUT, 0.0, 1.0)
		if closing >= FADE_OUT:
			_unlock_input()
			finished.emit(skipped)
			queue_free()
		return
	elapsed += delta
	var reveal_t: float = style["reveal"]
	if not revealed and elapsed >= reveal_t:
		_do_reveal()
	if elapsed >= float(style["dur"]):
		closing = 0.0
		return
	_flash = maxf(0.0, _flash - delta * 1.1)
	_shake = maxf(0.0, _shake - delta * 2.2)
	_update_particles(delta)
	_update_layout()
	_stage.queue_redraw()
	_front.queue_redraw()


# ---- timeline -----------------------------------------------------------------------

func _ramp(start: float, dur: float) -> float:
	return clampf((elapsed - start) / maxf(dur, 0.001), 0.0, 1.0)


func _do_reveal() -> void:
	revealed = true
	_flash = 1.0
	_shake = 1.0
	var a: Color = style["a"]
	var b: Color = style["b"]
	for i in 170:
		var ang := randf() * TAU
		var spd := randf_range(120.0, 620.0)
		_parts.append({"p": _focus(), "v": Vector2.from_angle(ang) * spd, "life": randf_range(1.2, 2.6), "max": 2.6,
			"size": randf_range(2.0, 6.0), "col": [a, b, Color.WHITE][i % 3], "kind": 0})
	Sfx.play("cine_boom", 1.0, 0.8 if tier >= 7 else 1.0)
	Sfx.play("cine_reveal", 0.9, 1.0)
	if tier >= 8:
		Sfx.play("cine_cosmic", 0.9, 1.0)
	Settings.vibrate(250 if tier < 7 else 400)


func _focus() -> Vector2:
	return Vector2(_sz.x * 0.5, _sz.y * 0.42)


func _update_layout() -> void:
	var reveal_t: float = style["reveal"]
	var base := minf(1.0, _sz.x * 0.82 / _icon.size.x) * 1.0
	var s: float
	var mod := Color.WHITE
	if not revealed:
		# the silhouette grows and trembles while the tension builds
		var k := _ramp(1.0, reveal_t - 1.0)
		s = base * lerpf(0.25, 0.62, k * k)
		var tremble := sin(elapsed * 38.0) * 2.2 * k * k
		_icon.position = _focus() - _icon.size * 0.5 + Vector2(tremble, 0)
		mod = Color(0, 0, 0, 0.92 * _ramp(1.0, 1.2))
	else:
		var k2 := _ramp(reveal_t, 0.9)
		s = base * lerpf(0.62, 1.05, 1.0 - pow(1.0 - k2, 3.0))
		s *= 1.0 + 0.025 * sin(elapsed * 2.2)
		var lift := _ramp(reveal_t, 0.5)
		mod = Color.WHITE.lerp(Color(1, 1, 1, 1), lift)
		_icon.position = _focus() - _icon.size * 0.5 + Vector2(0, sin(elapsed * 1.7) * 6.0)
	if _shake > 0.0:
		_icon.position += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * _shake
	_icon.scale = Vector2(s, s)
	_icon.pivot_offset = _icon.size * 0.5
	_icon.modulate = mod
	# texts
	_l_teaser.position = Vector2(0, _sz.y * 0.8)
	_l_teaser.size = Vector2(_sz.x, 50)
	var teaser_a := minf(_ramp(0.5, 0.8), 1.0 - _ramp(reveal_t - 0.7, 0.6))
	_l_teaser.modulate.a = clampf(teaser_a, 0.0, 1.0)
	_texts.position = Vector2(0, _sz.y * 0.67)
	_texts.size = Vector2(_sz.x, _sz.y * 0.3)
	_l_banner.modulate.a = _ramp(reveal_t + 0.4, 0.5)
	_l_name.modulate.a = _ramp(reveal_t + 0.9, 0.5)
	_l_info.modulate.a = _ramp(reveal_t + 1.3, 0.5)
	_l_new.modulate.a = _ramp(reveal_t + 1.6, 0.4) if is_new else 0.0
	_l_hint.modulate.a = _ramp(reveal_t + 1.9, 0.5) * (0.55 + 0.45 * sin(elapsed * 4.0))
	skip_button.text = "Continue  >" if revealed and elapsed > reveal_t + 1.4 else "Skip  >>"


# ---- particles ----------------------------------------------------------------------

func _update_particles(delta: float) -> void:
	var reveal_t: float = style["reveal"]
	var a: Color = style["a"]
	var b: Color = style["b"]
	# build-up: sparks stream in towards the fish; after the reveal: slow ambient glitter
	if not revealed:
		var rate := 40.0 * _ramp(0.8, reveal_t - 0.8)
		var n := int(rate * delta + randf())
		for i in n:
			var ang := randf() * TAU
			var r := maxf(_sz.x, _sz.y) * randf_range(0.55, 0.75)
			var pos := _focus() + Vector2.from_angle(ang) * r
			_parts.append({"p": pos, "v": (_focus() - pos).normalized() * randf_range(260.0, 520.0), "life": randf_range(1.0, 1.7),
				"max": 1.7, "size": randf_range(2.0, 4.5), "col": a if randf() < 0.6 else b, "kind": 1})
	elif randf() < delta * 30.0:
		_parts.append({"p": Vector2(randf() * _sz.x, _sz.y + 10.0), "v": Vector2(randf_range(-20, 20), randf_range(-140, -60)),
			"life": 3.0, "max": 3.0, "size": randf_range(2.0, 5.0), "col": a if randf() < 0.5 else b, "kind": 2})
	var keep: Array[Dictionary] = []
	for p in _parts:
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			continue
		var v: Vector2 = p["v"]
		if int(p["kind"]) == 0:
			v *= pow(0.35, delta)
			p["v"] = v
		p["p"] = (p["p"] as Vector2) + v * delta
		keep.append(p)
	_parts = keep
	if _parts.size() > 320:
		_parts = _parts.slice(_parts.size() - 320)


# ---- drawing ------------------------------------------------------------------------

static func _vig() -> GradientTexture2D:
	if _vignette == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.9)])
		_vignette = GradientTexture2D.new()
		_vignette.gradient = g
		_vignette.fill = GradientTexture2D.FILL_RADIAL
		_vignette.fill_from = Vector2(0.5, 0.5)
		_vignette.fill_to = Vector2(1.0, 0.5)
		_vignette.width = 128
		_vignette.height = 128
	return _vignette


func _h(i: int, salt := 0) -> float:
	return Util.hash01(i * 7919 + salt * 104729 + 17)


func _draw_stage() -> void:
	var c := _stage
	var bg: Color = style["bg"]
	var fade_in := _ramp(0.0, 0.7)
	c.draw_rect(Rect2(Vector2.ZERO, _sz), Color(bg.r, bg.g, bg.b, fade_in))
	match str(style["key"]):
		"mythic": _bg_mythic(c)
		"celestial": _bg_celestial(c)
		"divine": _bg_divine(c)
		"cosmic": _bg_cosmic(c)
	_draw_rings(c)
	c.draw_texture_rect(_vig(), Rect2(Vector2.ZERO, _sz), false, Color(1, 1, 1, fade_in))
	for p in _parts:
		var life_k := clampf(float(p["life"]) / maxf(float(p["max"]), 0.01), 0.0, 1.0)
		var col: Color = p["col"]
		col.a = minf(1.0, life_k * 1.6) * 0.95
		c.draw_circle(p["p"], float(p["size"]) * (0.6 + 0.4 * life_k), col)


func _draw_front() -> void:
	if _flash > 0.0:
		_front.draw_rect(Rect2(Vector2.ZERO, _sz), Color(1, 1, 1, clampf(_flash, 0.0, 1.0) * 0.9))
	var a: Color = style["a"]
	# letterbox bars slide in for the cinematic feel
	var bar := _sz.y * 0.07 * _ramp(0.0, 0.6) * (1.0 - _ramp(float(style["dur"]) - 0.4, 0.4))
	_front.draw_rect(Rect2(0, 0, _sz.x, bar), Color(0, 0, 0, 0.95))
	_front.draw_rect(Rect2(0, _sz.y - bar, _sz.x, bar), Color(0, 0, 0, 0.95))
	if revealed:
		var k := _ramp(float(style["reveal"]), 1.2)
		_front.draw_line(Vector2(_sz.x * (0.5 - 0.3 * k), _sz.y * 0.655), Vector2(_sz.x * (0.5 + 0.3 * k), _sz.y * 0.655),
			Color(a.r, a.g, a.b, 0.8 * k), 3.0)


func _rays(c: Control, count: int, rot: float, col: Color, inner: float, outer: float, width: float) -> void:
	var f := _focus()
	for i in count:
		var a0 := rot + TAU * float(i) / float(count)
		var a1 := a0 + width
		c.draw_colored_polygon(PackedVector2Array([f + Vector2.from_angle(a0) * inner, f + Vector2.from_angle(a0) * outer,
			f + Vector2.from_angle(a1) * outer, f + Vector2.from_angle(a1) * inner]), col)


func _draw_rings(c: Control) -> void:
	var a: Color = style["a"]
	var b: Color = style["b"]
	var reveal_t: float = style["reveal"]
	var f := _focus()
	# pulsing rings during the build-up that get faster and brighter
	if not revealed:
		var k := _ramp(0.8, reveal_t - 0.8)
		var period := lerpf(1.1, 0.35, k)
		for i in 4:
			var ph := fmod(elapsed / period + float(i) * 0.25, 1.0)
			var col := a
			col.a = (1.0 - ph) * 0.5 * k
			c.draw_arc(f, lerpf(40.0, _sz.x * 0.45, ph), 0.0, TAU, 56, col, 3.0)
	else:
		for i in 3:
			var r := _ramp(reveal_t + float(i) * 0.18, 1.3)
			if r > 0.0 and r < 1.0:
				var col2 := b if i % 2 == 0 else a
				col2.a = (1.0 - r) * 0.85
				c.draw_arc(f, r * _sz.x * 0.8, 0.0, TAU, 72, col2, 7.0 - 4.0 * r)
		# a steady halo behind the fish
		var halo := a
		halo.a = 0.22 + 0.08 * sin(elapsed * 2.0)
		c.draw_circle(f, minf(_sz.x, _sz.y) * 0.34, halo)


func _bolt(seed_i: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var f := _focus()
	var x := f.x + (_h(seed_i, 1) - 0.5) * _sz.x * 0.7
	var y := 0.0
	var steps := 9
	for i in steps + 1:
		var k := float(i) / float(steps)
		var tx := lerpf(x, f.x + (_h(seed_i, 2) - 0.5) * 80.0, k)
		var ty := lerpf(y, f.y * 0.95, k)
		pts.append(Vector2(tx + (_h(seed_i * 31 + i, 3) - 0.5) * 70.0 * (1.0 - k * 0.5), ty))
	return pts


func _bg_mythic(c: Control) -> void:
	var a: Color = style["a"]
	var b: Color = style["b"]
	var k := _ramp(0.3, 2.0)
	# slanting rain
	for i in 80:
		var x := fmod(_h(i) * (_sz.x + 300.0) - elapsed * 120.0 * (0.5 + _h(i, 4)) + 3000.0, _sz.x + 300.0)
		var y := fmod(_h(i, 2) * _sz.y + elapsed * (700.0 + 500.0 * _h(i, 5)), _sz.y + 100.0) - 50.0
		c.draw_line(Vector2(x, y), Vector2(x - 26.0, y + 70.0), Color(1, 0.7, 0.75, 0.22 * k), 2.0)
	# the storm gathers: rotating blood-red rays behind the fish
	_rays(c, 10, elapsed * 0.25, Color(a.r, a.g, a.b, 0.10 + 0.10 * k), 20.0, _sz.x, 0.12)
	# lightning
	for bi in [0.9, 1.6, 2.2, 2.7, 3.0]:
		var dt := elapsed - float(bi)
		if dt >= 0.0 and dt < 0.22:
			var pts := _bolt(int(float(bi) * 10.0))
			var al := 1.0 - dt / 0.22
			c.draw_polyline(pts, Color(a.r, a.g, a.b, 0.5 * al), 14.0)
			c.draw_polyline(pts, Color(1, 0.95, 0.9, al), 4.0)
			c.draw_rect(Rect2(Vector2.ZERO, _sz), Color(1, 0.8, 0.8, 0.16 * al))
	# the sea heaving at the bottom
	for w in 3:
		var pts2 := PackedVector2Array()
		for i in 25:
			var x2 := _sz.x * float(i) / 24.0
			pts2.append(Vector2(x2, _sz.y * (0.9 + 0.02 * w) + sin(x2 * 0.012 + elapsed * (1.5 + w * 0.4)) * 14.0))
		c.draw_polyline(pts2, Color(b.r, b.g, b.b, 0.18), 6.0)


func _bg_celestial(c: Control) -> void:
	var a: Color = style["a"]
	var b: Color = style["b"]
	for i in 150:
		var tw := 0.5 + 0.5 * sin(elapsed * (1.0 + _h(i, 3) * 2.0) + _h(i, 4) * 6.0)
		var p := Vector2(_h(i) * _sz.x, _h(i, 2) * _sz.y * 0.85)
		c.draw_circle(p, 1.0 + _h(i, 5) * 2.2, Color(1, 1, 1, 0.25 + 0.65 * tw))
	# aurora ribbons
	var k := _ramp(0.4, 1.5)
	for band in 3:
		var col := [a, b, Color("6affb0")][band] as Color
		for layer in 4:
			var pts := PackedVector2Array()
			for i in 31:
				var x := _sz.x * float(i) / 30.0
				var y := _sz.y * (0.2 + 0.09 * band) + sin(x * 0.004 + elapsed * (0.5 + 0.2 * band) + band * 2.0) * _sz.y * 0.07 \
					+ layer * 9.0
				pts.append(Vector2(x, y))
			c.draw_polyline(pts, Color(col.r, col.g, col.b, (0.05 + 0.02 * (3 - layer)) * k), 70.0 - layer * 14.0)
	# falling stars
	for i in 6:
		var ph := fmod(elapsed * 0.55 + _h(i, 7), 1.0)
		var s := Vector2(_h(i, 8) * _sz.x * 1.2, -40.0 + ph * _sz.y * 0.9)
		c.draw_line(s, s - Vector2(60, 40) * (1.0 - ph * 0.3), Color(1, 1, 1, 0.8 * (1.0 - ph)), 3.0)
	if revealed:
		var f := _focus()
		var rr := minf(_sz.x, _sz.y) * 0.38
		for m in 2:
			c.draw_arc(f, rr + m * 16.0, elapsed * (0.4 + m * 0.2), elapsed * (0.4 + m * 0.2) + PI * 1.3, 48, Color(a.r, a.g, a.b, 0.7), 4.0)


func _bg_divine(c: Control) -> void:
	var a: Color = style["a"]
	var k := _ramp(0.5, 2.6)
	var f := _focus()
	# a column of light descends from above
	var w := _sz.x * (0.05 + 0.20 * k)
	for i in 4:
		c.draw_rect(Rect2(f.x - w * (1.0 - i * 0.2) * 0.5, 0, w * (1.0 - i * 0.2), f.y + 60.0), Color(a.r, a.g, a.b, 0.07 * k))
	_rays(c, 18, elapsed * 0.18, Color(a.r, a.g, a.b, 0.07 + 0.16 * _ramp(float(style["reveal"]) - 1.0, 1.5)), 30.0, _sz.x * 1.1, 0.09)
	# two slowly turning halos
	for m in 2:
		var rr := minf(_sz.x, _sz.y) * (0.27 + 0.07 * m) * (0.5 + 0.5 * k)
		for seg in 8:
			var a0 := elapsed * (0.5 - 0.9 * m) + TAU * float(seg) / 8.0
			c.draw_arc(f, rr, a0, a0 + TAU / 8.0 * 0.6, 12, Color(a.r, a.g, a.b, 0.75 * k), 5.0)
	# drifting feathers of light
	for i in 36:
		var ph := fmod(elapsed * (0.06 + 0.05 * _h(i, 2)) + _h(i), 1.0)
		var p := Vector2(_h(i, 3) * _sz.x + sin(elapsed + i) * 24.0, _sz.y * (1.1 - ph * 1.2))
		c.draw_line(p, p + Vector2(8, -18), Color(1, 1, 0.9, 0.5 * k), 3.0)


func _bg_cosmic(c: Control) -> void:
	var a: Color = style["a"]
	var f := _focus()
	var reveal_t: float = style["reveal"]
	var k := _ramp(0.2, 2.5)
	var warp := 0.25 + 1.6 * _ramp(reveal_t - 2.0, 2.0)
	# starfield rushing past (hyperspace streaks)
	for i in 110:
		var ang := _h(i) * TAU
		var ph := fmod(elapsed * warp * (0.15 + 0.5 * _h(i, 2)) + _h(i, 3), 1.0)
		var d := ph * ph * maxf(_sz.x, _sz.y) * 0.75
		var dir := Vector2.from_angle(ang)
		var col := Color.from_hsv(fmod(_h(i, 4) * 0.5 + 0.55, 1.0), 0.3, 1.0, 0.85 * minf(1.0, ph * 3.0))
		c.draw_line(f + dir * d, f + dir * (d + 4.0 + 40.0 * warp * ph), col, 1.5 + 2.0 * ph)
	# spiral galaxy arms around the focus (they tighten and brighten towards the reveal)
	if not revealed:
		var spin := elapsed * 0.9
		for arm in 3:
			for j in 46:
				var kk := float(j) / 45.0
				var r := 14.0 + kk * minf(_sz.x, _sz.y) * 0.42 * k
				var ang2 := spin + arm * TAU / 3.0 + kk * 5.0
				var col2 := Color.from_hsv(fmod(0.55 + kk * 0.4 + elapsed * 0.05, 1.0), 0.65, 1.0, 0.55 * (1.0 - kk * 0.6) * k)
				c.draw_circle(f + Vector2.from_angle(ang2) * r, 2.0 + 3.0 * (1.0 - kk), col2)
		# the black hole at the centre pulls the silhouette in
		var hole := (14.0 + 26.0 * _ramp(0.5, reveal_t - 1.0)) * k
		c.draw_arc(f, hole + 6.0, 0.0, TAU, 40, Color(a.r, a.g, a.b, 0.9 * k), 6.0)
		c.draw_circle(f, hole, Color(0, 0, 0, 0.95))
	else:
		# rainbow shock-ring after the reveal
		var r2 := _ramp(reveal_t, 1.8)
		if r2 < 1.0:
			for seg in 36:
				var a0 := TAU * float(seg) / 36.0
				c.draw_arc(f, r2 * _sz.x * 0.7, a0, a0 + TAU / 36.0 + 0.02, 6, Color.from_hsv(float(seg) / 36.0, 0.8, 1.0, 1.0 - r2), 9.0)
