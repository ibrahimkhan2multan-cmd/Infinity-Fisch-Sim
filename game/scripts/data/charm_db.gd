class_name CharmDB
extends RefCounted
## Lucky charms. Equip up to CHARM_SLOTS at once: each adds Luck (rarer fish and
## mutations) and/or Calm (the fish moves slower in the reel bar, so it is easier
## to keep the bar on it).

const SLOTS := 3
const SECRET_CHARM := "cosmos"
## The Abyssal Leviathan's prize (see Atlantis): the best charm in the game, stronger than the Heart of the Cosmos.
const CROWN := "leviathan_crown"
## Charms that only cave chests hold (never sold); all below the Heart of the Cosmos.
const CAVE_CHARMS := ["stormglass", "scarab_amulet", "soul_lantern", "jade_idol", "cloudheart"]
const MAX_CALM := 0.5   ## combined calm is capped so the minigame never becomes trivial

static func build() -> Dictionary:
	var rows: Array = [
		# id, name, price, level, luck, calm, rarity, colour, desc
		["clover", "Four-Leaf Clover", 200, 1, 0.10, 0.00, 0, "5ccf6a", "A pressed lucky clover. Rarer fish take the bait a little more often."],
		["shell", "Seashell Charm", 250, 1, 0.00, 0.08, 0, "f2c9a0", "Hums like the sea. Fish move a little slower in the reel bar."],
		["knot", "Angler's Knot", 600, 3, 0.07, 0.07, 1, "d9c28a", "A sailor's knot: a bit of luck and a bit of calm."],
		["coin", "Lucky Coin", 800, 5, 0.20, 0.00, 1, "ffd23f", "Heads you win. A solid luck boost."],
		["moonstone", "Moonstone", 1000, 6, 0.00, 0.16, 2, "b9c8ff", "Cool and quiet. Fish tire out noticeably slower."],
		["horseshoe", "Golden Horseshoe", 3000, 10, 0.40, 0.00, 3, "ffb43a", "Pure good fortune. Big luck for rare and epic fish."],
		["pearl", "Tide Pearl", 3500, 11, 0.00, 0.26, 3, "9ff0e6", "The tide itself eases the fight. Fish are much slower."],
		["starfall", "Starfall Pendant", 9000, 16, 0.65, 0.00, 4, "ff9dd8", "A fallen star. Legendary fish notice you."],
		["tooth", "Leviathan Tooth", 10000, 17, 0.00, 0.36, 4, "e8e2d2", "Taken from something huge. Even monsters slow down for it."],
		["infinity", "Infinity Charm", 30000, 22, 0.80, 0.25, 5, "ffe066", "Luck without end and a calm sea. A golden charm."],
		# Late-game charms (Blossom / Crystal / Starfall era). All below the secret Heart of the Cosmos.
		["petal", "Petal Talisman", 90000, 26, 1.00, 0.10, 5, "ffb3d1", "Blessed at the Blossom shrine. Mythic fish drift towards you."],
		["prism_eye", "Eye of the Prism", 160000, 29, 0.00, 0.38, 6, "9fe8ff", "Sees every move the fish makes. They slow to a crawl."],
		["astral", "Astral Compass", 280000, 32, 1.40, 0.15, 6, "b0c4ff", "Points to the rarest water under the stars."],
		["nova", "Nova Core", 450000, 35, 1.70, 0.20, 7, "ffd27a", "A tiny star, still burning. Enormous luck."],
		["eternity", "Eternity Knot", 750000, 38, 1.90, 0.30, 7, "e6d2ff", "A knot with no end. The best charm money can buy."],
		# Secret reward of the Starfall mystery: the best charm in the game (not sold anywhere).
		# Cave chest charms (see CaveDB): luck and calm both a little under the Heart of the Cosmos.
		["stormglass", "Stormglass Charm", 0, 1, 1.85, 0.35, 7, "6ab8ff", "A shard of lightning glass from the Thunder Grotto."],
		["scarab_amulet", "Scarab Amulet", 0, 1, 1.90, 0.35, 7, "ffc84a", "A golden beetle that guards the Scarab Tomb."],
		["soul_lantern", "Soul Lantern", 0, 1, 1.80, 0.40, 7, "7affc8", "A tiny ghost-light. It keeps the fish calm."],
		["jade_idol", "Jade Idol", 0, 1, 1.95, 0.30, 7, "7aff6a", "A little jade face from the Root Cavern."],
		["cloudheart", "Cloudheart", 0, 1, 1.98, 0.38, 7, "d8ecff", "A piece of sky from the Sky Cavern. Almost as good as the Heart of the Cosmos."],
		["leviathan_crown", "Crown of the Leviathan", 0, 1, 2.60, 0.45, 8, "5affff", "Won from the Ancient Leviathan of Atlantis. The best charm there is: colossal luck and a calm sea."],
		["cosmos", "Heart of the Cosmos", 0, 1, 2.00, 0.40, 8, "c9a8ff", "A star that chose you. The best charm there is: huge luck and a very calm sea."],
	]
	var out := {}
	for r in rows:
		var c := DataTypes.Charm.new()
		c.id = r[0]
		c.name = r[1]
		c.price = r[2]
		c.level_req = r[3]
		c.luck = r[4]
		c.calm = r[5]
		c.rarity = r[6]
		c.color = Color(r[7])
		c.desc = r[8]
		c.secret = c.id == SECRET_CHARM or c.id == CROWN or CAVE_CHARMS.has(c.id)
		out[c.id] = c
	return out
