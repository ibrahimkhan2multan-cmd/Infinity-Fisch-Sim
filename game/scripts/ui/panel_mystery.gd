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
		"star_stone": title = String(StarMystery.STONES[target]["name"]) if StarMystery.STONES.has(target) else "Stone"
		"hollow_stone": title = String(Hollow.STONES[target]["name"]) if Hollow.STONES.has(target) else "Stone"
		"hollow_warden": title = "The Warden"
		"hollow_seal": title = "The Seal"
		"astra": title = "Astra the Stargazer"
		"maren": title = "Maren the Tidecaller"
		"altar": title = "Altar of the Star Temple"
		_: title = "Mystery Journal"
	if _title_label != null:
		_title_label.text = title


func _populate(_t: int) -> void:
	match mode:
		"stone": _stone()
		"hermit": _hermit()
		"star_stone": _star_stone()
		"hollow_stone": _hollow_stone()
		"hollow_warden": _hollow_warden()
		"hollow_seal": _hollow_seal()
		"astra": _astra()
		"maren": _maren()
		"altar": _altar()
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


# ---- the Starfall Vigil ------------------------------------------------------------

func _star_stone() -> void:
	if not StarMystery.STONES.has(target):
		add_note("Nothing happens.")
		return
	var st: Dictionary = StarMystery.STONES[target]
	if StarMystery.has_shard(target):
		add_note("The %s is quiet now. You hold the %s." % [st["name"], StarMystery.SHARD_NAMES[target]], UI.C_GOOD)
		_result_note()
		return
	add_note(str(st["question"]), UI.C_TEXT)
	add_note("Clue: " + str(st["clue"]))
	_result_note()
	var wait := StarMystery.seconds_locked(target)
	if wait > 0:
		live = true
		add_note("The stone is silent for %d more seconds..." % wait, UI.C_BAD)
	else:
		live = false
	_options(st["options"], func(i: int):
		var r := StarMystery.answer_stone(target, i)
		_say(str(r["text"]), bool(r["ok"])), wait <= 0)


func _astra() -> void:
	if not StarMystery.started():
		add_note("A woman in a midnight-blue hood lowers her telescope. \"A star fell on these islands long ago and broke into three shards. " +
			"One lies on Blossom Isle, one on Crystal Isle and one here. Each is guarded by a stone that asks about its island. " +
			"Bring me all three and I will tell you how they go together. What waits for you at the end is the best charm there is.\"", UI.C_TEXT)
		add_row("Accept the mystery", "Adds the Starfall Vigil to your Mystery Journal (Pause menu).",
			[["Begin", func():
				StarMystery.begin()
				_say("The Mystery Journal now lists every step.", true), true, UI.C_GOOD]])
		_result_note()
		return
	if StarMystery.done():
		add_note("\"The Heart of the Cosmos chose you. Fish well, friend.\"", UI.C_GOOD)
		return
	if not StarMystery.all_shards():
		add_note("\"You hold %d of 3 shards. The Petal Stone is on Blossom Isle (east), the Prism Stone on Crystal Isle (west), and the Star Stone here on Starfall Isle. " % StarMystery.shard_count() +
			"Each asks you to count something that really stands on its island.\"", UI.C_TEXT)
		for k in StarMystery.SHARDS:
			add_row(str(StarMystery.SHARD_NAMES[k]), "found" if StarMystery.has_shard(k) else str(StarMystery.STONES[k]["island"]),
				[], UI.C_GOOD if StarMystery.has_shard(k) else UI.C_TEXT)
		return
	if not StarMystery.altar_open():
		add_note("\"Three shards! Listen well. Place them on the altar of the Star Temple, in the order of this verse:\"", UI.C_TEXT)
		add_note("\"%s\"" % StarMystery.VERSE, UI.C_GOLD)
		add_note("The altar is in the middle of the white marble temple on this island.")
	else:
		add_note("\"The altar is open. Go and take what is yours.\"", UI.C_GOOD)


func _maren() -> void:
	if not Regalia.started():
		add_note("A tall woman with salt in her hair looks up from a tide chart. \"The Drowned King wore a crown, held a trident and sealed his treaties with a signet. " +
			"His chalice and his pearl went down with him. Five pieces, scattered into five waters. Fish them up and I will forge them into a rod 500% better than the best any shop sells.\"", UI.C_TEXT)
		add_note("\"I will tell you where each one sleeps. You must work out which water that is.\"", UI.C_TEXT)
		add_row("Accept the mystery", "Adds the Drowned Regalia to your Mystery Journal (Pause menu).",
			[["Begin", func():
				Regalia.begin()
				_say("Every bite in the right water can now bring up a piece (40% each, and every miss raises the next chance).", true), true, UI.C_GOOD]])
		_result_note()
		return
	if Regalia.done():
		add_note("\"The regalia sings in your hands. Fish well, friend.\"", UI.C_GOOD)
		return
	add_note("\"You hold %d of 5 pieces. Cast a line in the right water: each bite has a 40% chance to bring one up, rising with every miss until it comes. Auto fishing works too.\"" % Regalia.piece_count(), UI.C_TEXT)
	for k in Regalia.PIECES:
		if Regalia.has_piece(k):
			add_row(str(Regalia.NAMES[k]), "found", [], UI.C_GOOD)
		else:
			add_row(str(Regalia.NAMES[k]), str(Regalia.RIDDLES[k]) + Regalia.miss_text(k), [], UI.C_TEXT)
	_result_note()
	if Regalia.all_pieces():
		add_note("\"All five! Give them to me.\"", UI.C_GOLD)
		add_row("Forge the rod", "Melts the five pieces into the Regalia of the Drowned King.",
			[["Forge it", func():
				var r := Regalia.forge()
				_say(str(r["text"]), bool(r["ok"])), true, UI.C_GOLD]])


func _altar() -> void:
	if StarMystery.done():
		add_note("The altar is quiet. The Heart of the Cosmos is yours.", UI.C_GOOD)
		return
	if StarMystery.altar_open():
		add_note("The altar is open. The Heart of the Cosmos waits in the chest beside it.", UI.C_GOOD)
		return
	if not StarMystery.all_shards():
		add_note("A round altar of white marble with three empty sockets. You need all three shards of the fallen star.", UI.C_TEXT)
		add_note("You hold %d of 3. Astra the stargazer (observatory on the hill) knows more." % StarMystery.shard_count())
		return
	add_note("Three sockets. Place the shards one by one. A wrong order makes them all fall back. Astra's verse tells the order.", UI.C_TEXT)
	_result_note()
	var placed := StarMystery.placed_list()
	add_note("On the altar now: %s" % (", ".join(placed.map(func(k): return StarMystery.SHARD_NAMES[k])) if not placed.is_empty() else "nothing"))
	for k in StarMystery.SHARDS:
		if placed.has(k):
			add_row(str(StarMystery.SHARD_NAMES[k]), "on the altar", [], UI.C_GOOD)
		else:
			add_row(str(StarMystery.SHARD_NAMES[k]), "", [["Place", func():
				var r := StarMystery.place_shard(k)
				_say(str(r["text"]), bool(r["ok"])), true, UI.C_GOLD]])


# ---- the Hollow Seal ---------------------------------------------------------------

func _hollow_stone() -> void:
	if not Hollow.STONES.has(target):
		add_note("Nothing happens.")
		return
	var st: Dictionary = Hollow.STONES[target]
	if Hollow.has_key(target):
		add_note("The %s is quiet now. You hold the %s." % [st["name"], Hollow.KEY_NAMES[target]], UI.C_GOOD)
		_result_note()
		return
	add_note(str(st["question"]), UI.C_TEXT)
	add_note("Clue: " + str(st["clue"]))
	_result_note()
	if str(st["kind"]) == "offer":
		var has := Hollow.offerable_fish() >= 0
		add_row("Offer a fish from the Hollow Deep", "Gives away the cheapest Deep fish in your bag." if has else "Your bag holds no fish from the Hollow Deep yet.",
			[["Offer", func():
				var r := Hollow.offer_fish()
				_say(str(r["text"]), bool(r["ok"])), has, UI.C_GOLD]])
		return
	var wait := Hollow.seconds_locked(target)
	if wait > 0:
		live = true
		add_note("The stone is silent for %d more seconds..." % wait, UI.C_BAD)
	else:
		live = false
	_options(st["options"], func(i: int):
		var r := Hollow.answer_stone(target, i)
		_say(str(r["text"]), bool(r["ok"])), wait <= 0)


func _hollow_warden() -> void:
	if Hollow.done():
		add_note("\"The mountain lets you pass, and the Hollow God's rod with you. Come back and fish the Deep whenever you like.\"", UI.C_GOOD)
		return
	if Hollow.seal_open():
		add_note("\"The Seal is broken. The chest beside it holds what the mountain kept for you.\"", UI.C_GOOD)
		return
	if not Hollow.all_keys():
		add_note("\"I am the Warden. The mountain sealed itself behind you to guard what sleeps down here, and only the Seal's three keys will open it. " +
			"They lie on the three other islands, each guarded by a stone: the Tide Stone (west), the Ember Stone (east) and the Echo Stone (north). " +
			"You will have to swim between the islands. Fish the lake; the Deep keeps better fish than any sea above.\"", UI.C_TEXT)
		add_note("You hold %d of 3 keys." % Hollow.key_count())
		for k in Hollow.KEYS:
			add_row(str(Hollow.KEY_NAMES[k]), "found" if Hollow.has_key(k) else str(Hollow.STONES[k]["island"]),
				[], UI.C_GOOD if Hollow.has_key(k) else UI.C_TEXT)
		return
	add_note("\"Three keys! Listen well. Place them on the Seal, in the order of this verse:\"", UI.C_TEXT)
	add_note("\"%s\"" % Hollow.VERSE, UI.C_GOLD)
	add_note("The Seal is the great stone slab at the south edge of this island.")


func _hollow_seal() -> void:
	if Hollow.seal_open():
		add_note("The Seal is broken. The way out is open.", UI.C_GOOD)
		return
	if not Hollow.all_keys():
		add_note("A great slab of stone with three sockets, set in the mountain. The tunnel behind it is blocked by fallen rock. You need all three keys.", UI.C_TEXT)
		add_note("You hold %d of 3. The Warden knows more." % Hollow.key_count())
		return
	add_note("Three sockets. Place the keys one by one. A wrong order makes them all fall back. The Warden's verse tells the order.", UI.C_TEXT)
	_result_note()
	var placed := Hollow.placed_list()
	add_note("In the Seal now: %s" % (", ".join(placed.map(func(k): return Hollow.KEY_NAMES[k])) if not placed.is_empty() else "nothing"))
	for k in Hollow.KEYS:
		if placed.has(k):
			add_row(str(Hollow.KEY_NAMES[k]), "in the Seal", [], UI.C_GOOD)
		else:
			add_row(str(Hollow.KEY_NAMES[k]), "", [["Place", func():
				var r := Hollow.place_key(k)
				_say(str(r["text"]), bool(r["ok"])), true, UI.C_GOLD]])


# ---- journal ---------------------------------------------------------------------

func _journal() -> void:
	if Mystery.started():
		add_header("The Three Keys (main island)")
		for line in Mystery.journal():
			var done: bool = line[1]
			add_row(("[x] " if done else "[ ] ") + str(line[0]), "", [], UI.C_GOOD if done else UI.C_TEXT)
		if Mystery.done():
			add_note("Mystery solved. The Relic of the Three Keys is yours.", UI.C_GOLD)
	if StarMystery.started():
		add_header("The Starfall Vigil (Blossom, Crystal and Starfall)")
		for line in StarMystery.journal():
			var sdone: bool = line[1]
			add_row(("[x] " if sdone else "[ ] ") + str(line[0]), "", [], UI.C_GOOD if sdone else UI.C_TEXT)
		if StarMystery.done():
			add_note("Mystery solved. The Heart of the Cosmos is yours.", UI.C_GOLD)
	if Regalia.started():
		add_header("The Drowned Regalia (five waters)")
		for line in Regalia.journal():
			var rdone: bool = line[1]
			add_row(("[x] " if rdone else "[ ] ") + str(line[0]), "", [], UI.C_GOOD if rdone else UI.C_TEXT)
		if Regalia.done():
			add_note("Mystery solved. The Regalia of the Drowned King is yours.", UI.C_GOLD)
	if Hollow.started():
		add_header("The Hollow Seal (Hollowmaw Isle)")
		for line in Hollow.journal():
			var hdone: bool = line[1]
			add_row(("[x] " if hdone else "[ ] ") + str(line[0]), "", [], UI.C_GOOD if hdone else UI.C_TEXT)
		if Hollow.done():
			add_note("Mystery solved. The Rod of the Hollow God is yours.", UI.C_GOLD)
	if not Mystery.started() and not StarMystery.started() and not Regalia.started() and not Hollow.started():
		add_note("No mystery started yet. Hermit Orrin lives west of the Ancient Ruins; Astra lives on Starfall Isle; Maren the Tidecaller waits on the Trench Platform (a notice in the village mentions her). Hollowmaw Isle has a tunnel (permit: level 30, $100,000).", UI.C_DIM)
