extends RefCounted
## Free DLC "Angler's Gift Pack": 2 fish, 1 charm, 1 bait. Only adds content, nothing is replaced.

func apply(data: Node) -> void:
	_fish(data, "sunny_carp", "Sunny Carp", 1, ["lake"], 180, 0.5, 3.0, 0.3, "day", "clear", "ffd24a", "fff2a8", 0,
		"A golden carp that only bites on bright days.")
	_fish(data, "gift_clam", "Gift Clam", 2, ["ocean"], 420, 0.3, 2.0, 0.4, "any", "any", "f2c9d8", "c98fb0", 1,
		"A clam that sometimes keeps a little something inside.")
	var c := DataTypes.Charm.new()
	c.id = "gift_clover"
	c.name = "Gift Clover"
	c.price = 1500
	c.level_req = 2
	c.luck = 0.30
	c.calm = 0.05
	c.rarity = 2
	c.color = Color("7ee08a")
	c.desc = "Free DLC charm: a lucky clover with a ribbon."
	data.charms[c.id] = c
	var b := DataTypes.Bait.new()
	b.id = "sweet_corn"
	b.name = "Sweet Corn"
	b.price = 60
	b.luck = 0.15
	b.lure = 1.25
	b.desc = "Free DLC bait: carp love it."
	data.baits[b.id] = b


func _fish(data: Node, id: String, nm: String, rarity: int, waters: Array, price: int, min_w: float, max_w: float, diff: float,
		active: String, weather: String, c1: String, c2: String, shape: int, desc: String) -> void:
	var s := DataTypes.FishSpecies.new()
	s.id = id
	s.name = nm
	s.rarity = rarity
	for w in waters:
		s.waters.append(w)
	s.price = price
	s.min_w = min_w
	s.max_w = max_w
	s.difficulty = diff
	s.active = active
	s.weather = weather
	s.c1 = Color(c1)
	s.c2 = Color(c2)
	s.shape = shape
	s.desc = desc
	data.fish[id] = s
