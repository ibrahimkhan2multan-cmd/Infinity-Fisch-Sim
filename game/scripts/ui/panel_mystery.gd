class_name PanelMystery
extends PanelBase
## One screen for the island mystery: the rune stones' questions, Hermit Orrin's verses
## and the journal that lists every step (see Mystery).

var mode := "journal"     # "journal" | "stone" | "hermit"
var target := ""          # stone id
var _msg := ""
var _msg_color := UI.C_DIM


func _init() -> void:
	super()
	title = "Mystery"


func show_mode(p_mode: String, p_target := "") -> void:
	mode = p_mode
	target = p_target
	_msg = ""
	match mode:
		"stone": title = String(Mystery.STONES[target]["name"]) if Mystery.STONES.has(target) else "Stone"
		"hermit": title = "Hermit Orrin"
		_: title = "Mystery Journal"
	if _title_label != null:
		_title_label.text = title


func _populate(_t: int) -> void:
	match mode:
		"stone": _stone()
		"hermit": _hermit()
		_: _journal()


func _say(text: String, ok: bool) -> void:
	_msg = text
	_msg_color = UI.C_GOOD if ok else UI.C_BAD
	refresh()


func _result_note() -> void:
	if _msg != "":
		add_note(_msg, _msg_color)


func _options(opts: Array, on_pick: Callable, enabled := true) -> void:
	for i in opts.size():
		var idx := i
		add_row(str(opts[i]), "", [["Choose", func(): on_pick.call(idx), enabled, UI.C_GOLD]])


# ---- rune stones ---------------------------------------------------------------

func _stone() -> void:
	if not Mystery.STONES.has(target):
		add_note("Nothing happens.")
		return
	var st: Dictionary = Mystery.STONES[target]
	if Mystery.has_key(target):
		add_note("The %s is quiet now. You hold the %s." % [st["name"], Mystery.KEY_NAMES[target]], UI.C_GOOD)
		_result_note()
		return
	add_note(str(st["question"]), UI.C_TEXT)
	add_note("Clue: " + str(st["clue"]))
	_result_note()
	var wait := Mystery.seconds_locked(target)
	if wait > 0:
		live = true
		add_note("The stone is silent for %d more seconds..." % wait, UI.C_BAD)
	else:
		live = false
	_options(st["options"], func(i: int):
		var r := Mystery.answer_stone(target, i)
		_say(str(r["text"]), bool(r["ok"])), wait <= 0)


# ---- the hermit -----------------------------------------------------------------

func _hermit() -> void:
	if not Mystery.started():
		add_note("A hooded figure studies you. \"You fish like someone who looks, not only someone who catches. " +
			"This island keeps a secret: three rune stones, three keys, three doors. Find the stones, answer what they ask, " +
			"and come back to me with all three keys.\"", UI.C_TEXT)
		add_row("Accept the mystery", "Starts your Mystery Journal (Pause menu).",
			[["Begin", func():
				Mystery.begin()
				_say("The Mystery Journal now lists every step.", true), true, UI.C_GOOD]])
		return
	if Mystery.done():
		add_note("\"You have the Relic. Fish well, friend.\"", UI.C_GOOD)
		return
	if not Mystery.all_keys():
		add_note("\"You hold %d of 3 keys. The stones are hidden in the wild: one north-east of the lake, one on the west hills, one on the east coast. " % Mystery.key_count() +
			"Each asks about something you can count on this island.\"", UI.C_TEXT)
		add_note("Open the Mystery Journal from the Pause menu for each stone's clue.")
		return
	if not Mystery.doors_open():
		add_note("\"Three keys! But a key is useless without its door. Listen to my verses and tell me where each belongs.\"", UI.C_TEXT)
		_result_note()
		for k in Mystery.KEYS:
			if Mystery.knows_place(k):
				add_row(str(Mystery.KEY_NAMES[k]), "Understood.", [], UI.C_GOOD)
				continue
			add_header(str(Mystery.KEY_NAMES[k]))
			add_note("\"%s\"" % Mystery.VERSES[k], UI.C_TEXT)
			_options(Mystery.hermit_options(), func(i: int):
				var r := Mystery.answer_hermit(k, i)
				_say(str(r["text"]), bool(r["ok"])))
		return
	if Mystery.placed_count() < Mystery.KEYS.size():
		add_note("\"You know the doors. Three keyholes now shimmer at the landmarks. Not every lock is a real door, though.\"", UI.C_TEXT)
		_list_doors()
	else:
		add_note("\"The vault has risen at the Ancient Ruins. Go and claim what is yours.\"", UI.C_GOOD)


func _list_doors() -> void:
	for k in Mystery.KEYS:
		var place: String = Mystery.HOLES[Mystery.HOLE_ORDER[Mystery.hermit_answer_index(k)]]["name"]
		add_row(str(Mystery.KEY_NAMES[k]), "%s - %s" % [place, ("placed" if Mystery.is_placed(k) else "walk to the keyhole")],
			[], UI.C_GOOD if Mystery.is_placed(k) else UI.C_TEXT)


# ---- journal ---------------------------------------------------------------------

func _journal() -> void:
	add_note("Secret of the island. Everything happens on the main island.", UI.C_DIM)
	for line in Mystery.journal():
		var done: bool = line[1]
		add_row(("[x] " if done else "[ ] ") + str(line[0]), "", [], UI.C_GOOD if done else UI.C_TEXT)
	if Mystery.done():
		add_note("Mystery solved. The Relic of the Three Keys is yours.", UI.C_GOLD)
