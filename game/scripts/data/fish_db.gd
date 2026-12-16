class_name FishDB
extends RefCounted
## All 99 fish species. Compact table -> FishSpecies objects.
## Columns: id, name, rarity, waters, price, min_kg, max_kg, difficulty,
##          active, weather, colour1, colour2, shape, description

const _ROWS: Array = [
	# ---- Shallows (shore, salt) ----
	["sand_dab", "Sand Dab", 0, ["shore"], 9, 0.2, 0.8, 0.12, "any", "any", "c9b27a", "8c7650", 3, "Flat and sandy, hides on the seabed."],
	["silver_sprat", "Silver Sprat", 0, ["shore"], 6, 0.05, 0.2, 0.10, "any", "any", "cfd8e6", "9aa8bd", 0, "Tiny shoaling fish that glitters in the sun."],
	["striped_mullet", "Striped Mullet", 0, ["shore"], 14, 0.5, 2.2, 0.2, "any", "any", "a3b3b8", "5d6f75", 0, "A coastal grazer with bold dark stripes."],
	["sea_bream", "Sea Bream", 1, ["shore"], 42, 1.0, 3.5, 0.30, "any", "any", "e68c99", "b85563", 1, "A rosy, round-bodied favourite of local cooks."],
	["red_snapper", "Red Snapper", 2, ["shore"], 130, 2.0, 9.0, 0.45, "any", "rain", "d93a3a", "8c1f1f", 0, "Bites hardest when the rain rolls in."],
	["pearl_seahorse", "Pearl Seahorse", 3, ["shore"], 520, 0.1, 0.35, 0.60, "night", "any", "f4e9f5", "c9a8d6", 2, "Glows softly under the moon in quiet bays."],
	["coral_ghostfish", "Coral Ghostfish", 4, ["shore"], 2400, 2.0, 6.0, 0.75, "night", "clear", "b6f2f2", "6fc4c4", 0, "A translucent legend of the shallows."],
	# ---- Mirror Lake (lake, fresh) ----
	["pond_minnow", "Pond Minnow", 0, ["lake"], 30, 0.02, 0.1, 0.08, "any", "any", "c7d7a0", "86a05a", 0, "The tiniest lake dweller."],
	["bluegill", "Bluegill", 0, ["lake"], 32, 0.2, 0.9, 0.15, "any", "any", "4f86c9", "e9b44c", 1, "Cheeky, round and always hungry."],
	["silver_carp", "Silver Carp", 0, ["lake"], 36, 1.0, 5.0, 0.25, "any", "any", "c9d1d6", "8997a0", 0, "Leaps out of the water when startled."],
	["rainbow_trout", "Rainbow Trout", 1, ["lake"], 56, 0.7, 3.0, 0.32, "any", "any", "f2a6c6", "6cc7a8", 0, "A shimmering stripe runs along its flank."],
	["northern_pike", "Northern Pike", 2, ["lake"], 150, 2.0, 10.0, 0.50, "any", "any", "6f9c4f", "3d5a2c", 2, "A toothy ambush hunter."],
	["golden_koi", "Golden Koi", 3, ["lake"], 620, 1.0, 5.0, 0.60, "day", "clear", "ffc233", "ff8a1f", 0, "Prized for its blazing golden scales."],
	["ghost_sturgeon", "Ghost Sturgeon", 4, ["lake"], 2800, 8.0, 40.0, 0.80, "night", "any", "cfd8ee", "8a96b8", 4, "An ancient, pale giant of the deep lake."],
	["dragon_koi", "Moonlit Dragon Koi", 5, ["lake"], 15000, 3.0, 12.0, 0.95, "night", "clear", "7f66ff", "e5d9ff", 2, "Legend says it only surfaces on clear moonlit nights."],
	# ---- Silverrun River (river, fresh) ----
	["river_chub", "River Chub", 0, ["river"], 30, 0.2, 1.0, 0.15, "any", "any", "98a77c", "667555", 0, "Common in every riffle."],
	["river_perch", "River Perch", 0, ["river"], 32, 0.2, 1.2, 0.18, "any", "any", "c9b04a", "6b6e2c", 1, "Striped and feisty."],
	["brown_trout", "Brown Trout", 1, ["river"], 52, 0.5, 3.0, 0.30, "any", "any", "b88a5a", "6e4a2c", 0, "Spotted and wary of shadows."],
	["pink_salmon", "Pink Salmon", 1, ["river"], 60, 2.0, 6.0, 0.40, "day", "any", "ff8a7a", "c9534a", 0, "Runs upstream in the bright daylight."],
	["channel_catfish", "Channel Catfish", 2, ["river"], 140, 3.0, 15.0, 0.50, "night", "any", "6f7a85", "3d454d", 4, "A whiskered night prowler."],
	["electric_eel", "Electric Eel", 3, ["river"], 700, 2.0, 9.0, 0.70, "any", "storm", "4c73e8", "27388f", 2, "Crackles with energy during storms."],
	["emerald_arowana", "Emerald Arowana", 4, ["river"], 3000, 3.0, 10.0, 0.80, "day", "any", "35d98c", "128a55", 0, "A shining green dragon of the river."],
	# ---- Open Sea (ocean, salt) ----
	["atlantic_mackerel", "Atlantic Mackerel", 0, ["ocean"], 52, 0.4, 1.5, 0.25, "any", "any", "4d8fb8", "1f4a63", 0, "Fast, oily and everywhere."],
	["herring", "Herring", 0, ["ocean"], 45, 0.2, 0.7, 0.18, "any", "any", "b9c9d6", "6f8296", 0, "Swims in vast silver shoals."],
	["reef_squid", "Reef Squid", 1, ["ocean"], 95, 0.5, 4.0, 0.35, "night", "any", "e6a0cc", "9a5a86", 1, "Rises to the surface at night."],
	["yellowfin_tuna", "Yellowfin Tuna", 2, ["ocean"], 210, 12.0, 60.0, 0.55, "any", "any", "3a62b0", "e8c93a", 4, "Powerful and fast - a proper fight."],
	["mahi_mahi", "Mahi-Mahi", 2, ["ocean"], 190, 5.0, 20.0, 0.50, "day", "any", "35d97a", "e6d23a", 4, "Dazzling colours under the midday sun."],
	["swordfish", "Swordfish", 3, ["ocean"], 900, 30.0, 120.0, 0.70, "any", "any", "5a6f8c", "2b3a52", 4, "Its bill can slice through nets."],
	["blue_marlin", "Blue Marlin", 4, ["ocean"], 4200, 80.0, 250.0, 0.85, "any", "storm", "2455d6", "9ac2ff", 4, "The storm-chaser of the open sea."],
	["tempest_leviathan", "Tempest Leviathan Pup", 5, ["ocean"], 25000, 300.0, 600.0, 0.98, "any", "storm", "3f4d8c", "b9d4ff", 4, "A baby sea-giant born of thunderstorms."],
	# ---- Mangrove Bog (swamp, salt/brackish) ----
	["mudskipper", "Mudskipper", 0, ["swamp"], 65, 0.05, 0.3, 0.12, "any", "any", "8a8a56", "55552e", 0, "Walks on mud with its fins."],
	["mangrove_jack", "Mangrove Jack", 0, ["swamp"], 72, 0.5, 3.0, 0.22, "any", "any", "c4684a", "7a3a2a", 0, "Lurks among tangled roots."],
	["snakehead", "Snakehead", 1, ["swamp"], 110, 1.0, 6.0, 0.38, "any", "any", "6c7a3a", "3d4620", 2, "Can breathe air for short spells."],
	["alligator_gar", "Alligator Gar", 2, ["swamp"], 170, 5.0, 40.0, 0.55, "any", "rain", "7f8f4a", "4a5530", 2, "Armoured like a crocodile."],
	["ghost_frogfish", "Ghost Frogfish", 3, ["swamp"], 650, 0.5, 3.0, 0.65, "night", "fog", "d6e68a", "8a9c3c", 1, "Vanishes into the swamp mist."],
	["bog_dragon_eel", "Bog Dragon Eel", 4, ["swamp"], 3300, 5.0, 30.0, 0.82, "night", "rain", "58e068", "1f7a38", 2, "A glowing serpent of the rainy marsh."],
	["mire_warden", "Mire Warden", 5, ["swamp"], 18000, 40.0, 160.0, 0.96, "night", "fog", "3a7a45", "c9ff9a", 4, "Guardian of the bog. Seen by almost no-one."],
	# ---- Frostfin Waters (arctic) ----
	["arctic_char", "Arctic Char", 0, ["arctic"], 90, 0.4, 2.0, 0.25, "any", "any", "a8d6e8", "e8774a", 0, "Hardy and cold-loving."],
	["ice_cod", "Ice Cod", 0, ["arctic"], 98, 1.0, 6.0, 0.28, "any", "any", "d8e6ee", "8ea6b4", 0, "A pale cod from beneath the ice."],
	["frost_salmon", "Frost Salmon", 1, ["arctic"], 150, 2.0, 8.0, 0.40, "any", "any", "9ad0f0", "4a86c0", 0, "Ice-blue scales, ice-cold flesh."],
	["glacier_trout", "Glacier Trout", 2, ["arctic"], 240, 2.0, 10.0, 0.55, "day", "any", "cfeeff", "5aa3d6", 0, "Only bites in the pale daylight."],
	["ice_anglerfish", "Ice Anglerfish", 3, ["arctic"], 1000, 2.0, 12.0, 0.70, "night", "any", "7ad0ff", "2a5a8c", 1, "Lures prey with a frozen glow."],
	["crystal_icefish", "Crystal Icefish", 4, ["arctic"], 4800, 1.0, 5.0, 0.85, "any", "clear", "e6fbff", "9ad6f0", 0, "Nearly invisible, like living glass."],
	["aurora_whalepup", "Aurora Whale Pup", 5, ["arctic"], 30000, 200.0, 500.0, 0.98, "night", "clear", "5affc8", "9a6aff", 4, "Rippling like the northern lights."],
	# ---- Coral Atoll (reef) ----
	["reef_clownfish", "Reef Clownfish", 0, ["reef"], 78, 0.05, 0.25, 0.12, "any", "any", "ff8a2a", "fff2e0", 1, "Hides in the anemones and bickers with everyone."],
	["parrotfish", "Parrotfish", 0, ["reef"], 85, 0.5, 3.0, 0.22, "day", "any", "35d9a8", "ff6aa8", 0, "Crunches coral and paints the sand."],
	["surgeonfish", "Surgeonfish", 1, ["reef"], 130, 0.3, 1.5, 0.38, "any", "any", "3a7ae8", "ffd23a", 3, "A flat blue scalpel with a yellow tail."],
	["lionfish", "Lionfish", 2, ["reef"], 330, 0.3, 1.2, 0.55, "any", "any", "d9482a", "f2e6d0", 2, "Beautiful, spiny and best handled with care."],
	["mandarinfish", "Mandarinfish", 3, ["reef"], 1300, 0.05, 0.2, 0.70, "night", "any", "2a9ad9", "ff7a2a", 1, "A tiny living jewel that glows at dusk."],
	["napoleon_wrasse", "Napoleon Wrasse", 4, ["reef"], 5500, 30.0, 120.0, 0.85, "day", "clear", "2fb8a8", "7ae0d0", 4, "A gentle giant with a bumped brow."],
	["prism_manta", "Prismatic Manta", 5, ["reef"], 34000, 200.0, 450.0, 0.98, "day", "clear", "7a9aff", "ff8ad9", 3, "Glides like a rainbow through the sunlit reef."],
	# ---- Ember Isle (ember) ----
	["cinder_goby", "Cinder Goby", 0, ["ember"], 180, 0.05, 0.3, 0.15, "any", "any", "5a4a46", "ff8a3a", 0, "A little coal-coloured fish with glowing fins."],
	["ashfin_darter", "Ashfin Darter", 0, ["ember"], 190, 0.2, 1.0, 0.25, "any", "any", "8a8480", "d9482a", 0, "Darts through warm water faster than it should."],
	["obsidian_pike", "Obsidian Pike", 1, ["ember"], 290, 1.0, 6.0, 0.40, "any", "any", "1f1a1f", "7a5a8a", 2, "Glossy and black as volcanic glass."],
	["cinder_gar", "Cinder Gar", 2, ["ember"], 620, 3.0, 25.0, 0.55, "any", "rain", "8a3a2a", "f29a3a", 2, "Its scales glow like embers when it surfaces."],
	["ember_ray", "Ember Ray", 3, ["ember"], 2400, 5.0, 30.0, 0.70, "night", "any", "c9482a", "ffcf5a", 3, "Skims the seabed leaving a trail of sparks."],
	["phoenix_koi", "Phoenix Koi", 4, ["ember"], 9500, 2.0, 10.0, 0.85, "day", "clear", "ff5a1f", "ffe07a", 0, "Said to be reborn each sunrise from its own glow."],
	["magma_wyrm", "Magma Wyrm Pup", 5, ["ember"], 75000, 150.0, 400.0, 0.99, "night", "storm", "ff3a1f", "ffd34a", 4, "A baby serpent of molten rock. Almost no one has seen one."],
	# ---- Abyss Trench (deep) ----
	["lanternfish", "Lanternfish", 0, ["deep"], 130, 0.05, 0.4, 0.30, "any", "any", "3a5a8c", "7ad9ff", 0, "Thousands of tiny lights."],
	["viperfish", "Viperfish", 1, ["deep"], 220, 0.3, 2.0, 0.45, "any", "any", "3a4a5a", "7aa0b8", 2, "Fangs too big for its mouth."],
	["gulper_eel", "Gulper Eel", 2, ["deep"], 420, 1.0, 8.0, 0.60, "any", "any", "2a2a3a", "6a3a5a", 2, "A mouth like an umbrella."],
	["fangtooth", "Fangtooth", 3, ["deep"], 1600, 0.5, 5.0, 0.75, "any", "any", "2a3040", "9a8a6a", 1, "The most fearsome face in the trench."],
	["giant_squid", "Giant Squid", 4, ["deep"], 7000, 50.0, 250.0, 0.90, "night", "any", "a8386a", "e8a0c0", 1, "Eyes the size of dinner plates."],
	["abyssal_leviathan", "Abyssal Leviathan", 5, ["deep"], 60000, 400.0, 900.0, 0.99, "any", "storm", "1a1a3a", "ff4d6d", 4, "Mythic. Rumoured to guard the bottom of the world."],
	# ---- Beyond Mythic in the older waters (6 Celestial, 7 Divine, 8 Cosmic) ----
	["starlight_koi", "Starlight Koi", 6, ["lake"], 90000, 4.0, 14.0, 0.97, "night", "clear", "9ad0ff", "ffffff", 0, "Its scales hold a handful of real stars."],
	["seraph_whale", "Seraph Whale Calf", 7, ["ocean"], 420000, 500.0, 900.0, 0.99, "day", "clear", "ffe9a8", "ffffff", 4, "Sings a hymn that calms the whole sea."],
	["wisp_eel", "Will-o'-Wisp Eel", 6, ["swamp"], 110000, 20.0, 80.0, 0.97, "night", "fog", "9affc8", "3aff9a", 2, "A ghost-light that leads travellers deeper into the bog."],
	["borealis_wyrm", "Borealis Wyrm", 7, ["arctic"], 450000, 100.0, 400.0, 0.99, "night", "clear", "8affef", "b48aff", 2, "Coils through the sky as often as the sea."],
	["prism_oracle", "Prism Oracle", 7, ["reef"], 480000, 5.0, 40.0, 0.99, "day", "clear", "ffd0ff", "9affff", 1, "Every colour of the reef, answering at once."],
	["solar_phoenix", "Solar Flare Phoenix", 8, ["ember"], 2200000, 80.0, 200.0, 0.995, "day", "clear", "ffcf3a", "ff3a1f", 0, "A small sun with fins. It warms the water for miles."],
	["star_eater", "Star-Eater Angler", 8, ["deep"], 2500000, 500.0, 1500.0, 0.995, "night", "any", "0a0a1f", "ff4dff", 4, "Its lure is a dying star. Do not follow it."],
	# ---- Blossom Isle (blossom) ----
	["petal_minnow", "Petal Minnow", 0, ["blossom"], 320, 0.05, 0.3, 0.14, "any", "any", "ffc0d8", "ffffff", 0, "Tiny and pink as a falling petal."],
	["sakura_carp", "Sakura Carp", 0, ["blossom"], 340, 0.5, 3.0, 0.22, "any", "any", "ff9ac0", "fff0f5", 1, "Blossoms drift onto its back and stay there."],
	["lantern_fish", "Paper Lantern Fish", 1, ["blossom"], 520, 0.3, 2.0, 0.36, "night", "any", "ffb040", "ff6a3a", 1, "Glows like a festival lantern after dark."],
	["kitsune_koi", "Kitsune Koi", 2, ["blossom"], 1100, 1.0, 6.0, 0.52, "any", "any", "ff8a3a", "fff2e0", 0, "A fox-tailed koi that seems to be laughing at you."],
	["blossom_ray", "Blossom Ray", 3, ["blossom"], 4200, 3.0, 18.0, 0.68, "any", "any", "ffb6d8", "b86aa8", 3, "Its wings are patterned like cherry petals."],
	["torii_dragonfish", "Torii Dragonfish", 4, ["blossom"], 16000, 5.0, 25.0, 0.84, "night", "clear", "e0392b", "ffd36a", 2, "Swims through the red gate at dusk."],
	["sakura_serpent", "Sakura Serpent", 5, ["blossom"], 130000, 60.0, 250.0, 0.96, "night", "rain", "ffa8d0", "ffffff", 2, "A river dragon wrapped in drifting petals."],
	["heavenly_koi", "Heavenly Blossom Koi", 6, ["blossom"], 600000, 10.0, 40.0, 0.98, "day", "clear", "fff0f8", "ffb3d9", 0, "Said to bloom once in a hundred springs."],
	["kami_carp", "Kami Spirit Carp", 7, ["blossom"], 1800000, 20.0, 90.0, 0.995, "night", "clear", "c8f0ff", "ffd9ec", 1, "A guardian spirit wearing the shape of a carp."],
	# ---- Crystal Isle (crystal) ----
	["quartz_goby", "Quartz Goby", 0, ["crystal"], 430, 0.05, 0.4, 0.16, "any", "any", "e8e0f5", "b8a8d8", 0, "Clear as glass, hard to spot against the rocks."],
	["glass_tetra", "Glass Tetra", 0, ["crystal"], 450, 0.1, 0.6, 0.2, "any", "any", "bfeaff", "7ac8e8", 0, "You can almost see the water through it."],
	["amethyst_barb", "Amethyst Barb", 1, ["crystal"], 700, 0.4, 2.5, 0.38, "any", "any", "a86aff", "e0c8ff", 1, "A purple barb that flashes when it turns."],
	["geode_catfish", "Geode Catfish", 2, ["crystal"], 1500, 2.0, 12.0, 0.54, "night", "any", "6a5a8a", "c8a8ff", 4, "Hard shell outside, sparkling inside."],
	["opal_ray", "Opal Ray", 3, ["crystal"], 5600, 4.0, 22.0, 0.70, "any", "clear", "9affe8", "ff9ad8", 3, "Shifts from blue to pink with every wingbeat."],
	["diamondback_pike", "Diamondback Pike", 4, ["crystal"], 21000, 6.0, 30.0, 0.86, "day", "clear", "e8f8ff", "7ac8ff", 2, "Its flanks throw rainbows across the cavern wall."],
	["crystal_basilisk", "Crystal Basilisk Eel", 5, ["crystal"], 160000, 40.0, 180.0, 0.96, "night", "any", "7a3aff", "5affff", 2, "A glowing serpent grown from the isle's own crystals."],
	["aurum_prism_trout", "Aurum Prism Trout", 6, ["crystal"], 800000, 8.0, 30.0, 0.98, "day", "clear", "ffe48a", "ffffff", 0, "Pure light caught in the shape of a trout."],
	["chroma_wyrm", "Chroma Wyrm", 7, ["crystal"], 2400000, 100.0, 450.0, 0.995, "night", "clear", "ff5adc", "5affef", 2, "Every colour that ever existed, coiled together."],
	# ---- Starfall Isle (starfall) ----
	["stardust_sprat", "Stardust Sprat", 0, ["starfall"], 560, 0.05, 0.3, 0.16, "any", "any", "d8e0ff", "9aa8e8", 0, "Leaves a faint glitter wherever it swims."],
	["comet_minnow", "Comet Minnow", 0, ["starfall"], 580, 0.1, 0.5, 0.22, "any", "any", "bfd8ff", "ffffff", 0, "Streaks through the shallows with a pale tail."],
	["nebula_tetra", "Nebula Tetra", 1, ["starfall"], 900, 0.3, 2.0, 0.38, "night", "any", "8a6aff", "ff8ad8", 1, "Soft clouds of colour drift across its sides."],
	["meteor_cod", "Meteor Cod", 2, ["starfall"], 1900, 3.0, 18.0, 0.55, "any", "storm", "7a6a8a", "ffb86a", 4, "Hits the line like a falling rock."],
	["eclipse_angler", "Eclipse Angler", 3, ["starfall"], 7500, 4.0, 25.0, 0.72, "night", "any", "1a1a3a", "ffe08a", 1, "A dark disc ringed with a golden corona."],
	["constellation_ray", "Constellation Ray", 4, ["starfall"], 28000, 8.0, 40.0, 0.88, "night", "clear", "2a3a8a", "ffffff", 3, "Spots on its back trace real constellations."],
	["cometail_serpent", "Cometail Serpent", 5, ["starfall"], 200000, 80.0, 300.0, 0.97, "night", "any", "9ac8ff", "ffe8b0", 2, "Burns a bright trail through the deep."],
	["astral_arowana", "Astral Arowana", 6, ["starfall"], 900000, 12.0, 50.0, 0.98, "any", "clear", "ffe9a0", "9affff", 0, "Scales like hammered gold, eyes like two small planets."],
	["empyrean_whalefish", "Empyrean Whalefish", 7, ["starfall"], 2600000, 300.0, 900.0, 0.995, "night", "clear", "fff5c8", "8a9aff", 4, "A calm giant carrying a whole sky on its back."],
	["genesis_leviathan", "Genesis Leviathan", 8, ["starfall"], 9000000, 800.0, 2500.0, 0.999, "night", "clear", "ffffff", "ff6aff", 4, "The first fish. The last fish. It has been waiting for you."],
	# ---- Hollowmaw Isle (hollow) ----
	["rubble_minnow", "Rubble Minnow", 1, ["hollow"], 1980, 0.2, 1.5, 0.22, "any", "any", "5a626a", "b0bcc4", 0, "Lives between the fallen stones at the tunnel mouth."],
	["tunnel_darter", "Tunnel Darter", 2, ["hollow"], 4180, 1.0, 8.0, 0.4, "any", "any", "3a444c", "8ad0e0", 1, "Flickers in and out of the dark like a thought."],
	["gloomfin_perch", "Gloomfin Perch", 3, ["hollow"], 16500, 4.0, 22.0, 0.58, "night", "any", "2a3a44", "7a9ab0", 2, "Its fins glow only when it is afraid."],
	["maw_catfish", "Maw Catfish", 4, ["hollow"], 61600, 5.0, 30.0, 0.74, "any", "fog", "4a4a50", "c8c0b0", 2, "All mouth, and it is always hungry."],
	["hollow_pike", "Hollow Pike", 5, ["hollow"], 440000, 9.0, 45.0, 0.88, "any", "any", "3a4048", "d8e8f0", 1, "A long grey hunter that cruises the shore of the isle."],
	["echo_ray", "Echo Ray", 6, ["hollow"], 1980000, 90.0, 330.0, 0.96, "night", "any", "2a2f3a", "a0c0ff", 3, "It sings to the tunnel and the tunnel sings back."],
	["maw_wyrmling", "Maw Wyrmling", 7, ["hollow"], 5720000, 15.0, 55.0, 0.985, "night", "fog", "1a2028", "6ad0b0", 4, "A coil of stone-coloured scales; the mountain's own fish."],
	["keeper_of_the_maw", "Keeper of the Maw", 8, ["hollow"], 19800000, 350.0, 1000.0, 0.998, "night", "storm", "10151a", "80ffe0", 4, "The largest thing the island ever swallowed."],
	# ---- The Hollow Deep (hollow_deep) ----
	["glowcap_tetra", "Glowcap Tetra", 1, ["hollow_deep"], 5400, 0.2, 1.5, 0.22, "any", "any", "2a6a7a", "9affd8", 0, "A tiny fish with a lit mushroom cap on its head."],
	["crystal_loach", "Crystal Loach", 2, ["hollow_deep"], 11400, 1.0, 8.0, 0.4, "any", "any", "6a8ab0", "e0f4ff", 1, "Its scales are tiny mirrors."],
	["lantern_pike", "Lantern Pike", 3, ["hollow_deep"], 45000, 4.0, 22.0, 0.58, "any", "any", "1f4a5a", "ffe27a", 2, "Carries a little lamp on a stalk. The Warden's favourite."],
	["silent_eel", "Silent Eel", 4, ["hollow_deep"], 168000, 5.0, 30.0, 0.74, "night", "any", "1a2a3a", "6a9aff", 2, "Makes no sound, leaves no ripple."],
	["moonwell_koi", "Moonwell Koi", 5, ["hollow_deep"], 1200000, 9.0, 45.0, 0.88, "night", "any", "c8d8f0", "6a7aff", 0, "Swims in circles under a light that is not there."],
	["abyss_lantern_ray", "Abyss Lantern Ray", 6, ["hollow_deep"], 5400000, 90.0, 330.0, 0.96, "any", "any", "14283a", "5affd0", 3, "Glides under the islands, lighting the roots of stone."],
	["deepdark_leviathan", "Deepdark Leviathan", 7, ["hollow_deep"], 15600000, 15.0, 55.0, 0.985, "night", "any", "0a1218", "40ffc0", 4, "Older than the cave. Older than the lake."],
	["godfish_of_the_hollow", "Godfish of the Hollow", 8, ["hollow_deep"], 54000000, 350.0, 1000.0, 0.998, "any", "any", "ffffff", "80ffe8", 4, "The fish the Rod of the Hollow God was forged to catch."],
	# ---- Sunken Atlantis: Lantern Shallows (atlantis_shallows) ----
	["lamp_guppy", "Lamp Guppy", 1, ["atlantis_shallows"], 12000, 0.2, 1.5, 0.22, "any", "any", "e8c860", "fff2a0", 0, "A guppy with a lit lantern for a tail."],
	["brass_minnow", "Brass Minnow", 2, ["atlantis_shallows"], 26400, 1.0, 8.0, 0.4, "any", "any", "b8903a", "ffe08a", 1, "Scales like polished brass coins."],
	["marble_wrasse", "Marble Wrasse", 3, ["atlantis_shallows"], 96000, 4.0, 22.0, 0.58, "day", "any", "d8dce4", "8a9ab0", 2, "Veined white and grey, as if carved."],
	["pearl_angelfish", "Pearl Angelfish", 4, ["atlantis_shallows"], 360000, 5.0, 30.0, 0.74, "night", "any", "f4eef8", "c0a8e0", 2, "Its fins fan out like temple banners."],
	["aurora_seahorse", "Aurora Seahorse", 5, ["atlantis_shallows"], 2400000, 9.0, 45.0, 0.88, "any", "rain", "80e0d0", "ff9ac8", 0, "Shifts through every colour of dawn."],
	["opal_manta", "Opal Manta", 6, ["atlantis_shallows"], 10800000, 90.0, 330.0, 0.96, "night", "any", "b8d8f0", "f0b0ff", 3, "A wing of milky stone gliding over the plaza."],
	["citadel_sturgeon", "Citadel Sturgeon", 7, ["atlantis_shallows"], 31200000, 15.0, 55.0, 0.985, "night", "fog", "6a7a90", "ffd870", 4, "Armoured like the city's old gate."],
	["lantern_titan", "Lantern Titan", 8, ["atlantis_shallows"], 108000000, 350.0, 1000.0, 0.998, "any", "storm", "ffe9a0", "ffffff", 4, "The great light that guided ships home, long ago."],
	# ---- Sunken Atlantis: Sunken Forum (atlantis_ruins) ----
	["column_goby", "Column Goby", 1, ["atlantis_ruins"], 18000, 0.2, 1.5, 0.22, "any", "any", "8a96a8", "d8e0f0", 0, "Sleeps standing upright in broken pillars."],
	["mosaic_blenny", "Mosaic Blenny", 2, ["atlantis_ruins"], 39600, 1.0, 8.0, 0.4, "any", "any", "4a8ac8", "ffd24a", 1, "Patterned in tiny tiles of blue and gold."],
	["scholar_cod", "Scholar Cod", 3, ["atlantis_ruins"], 144000, 4.0, 22.0, 0.58, "day", "any", "7a8a78", "e8e0c0", 2, "Always seems to be reading something."],
	["senate_grouper", "Senate Grouper", 4, ["atlantis_ruins"], 540000, 5.0, 30.0, 0.74, "night", "any", "6a5a8a", "d0c8f0", 2, "Fat, slow and sure of itself."],
	["fresco_lionfish", "Fresco Lionfish", 5, ["atlantis_ruins"], 3600000, 9.0, 45.0, 0.88, "any", "rain", "d86a4a", "f8e0a0", 0, "Painted in the colours of the old wall art."],
	["oracle_eel", "Oracle Eel", 6, ["atlantis_ruins"], 16200000, 90.0, 330.0, 0.96, "night", "any", "3a6a8a", "a0f0ff", 3, "Its glowing eyes seem to know what you will catch."],
	["forum_tide_serpent", "Forum Tide Serpent", 7, ["atlantis_ruins"], 46800000, 15.0, 55.0, 0.985, "night", "fog", "2a5a6a", "60ffd0", 4, "Coils through the arches of the council hall."],
	["colossus_ray", "Colossus Ray", 8, ["atlantis_ruins"], 162000000, 350.0, 1000.0, 0.998, "any", "storm", "9ab0c8", "fff0b0", 4, "A ray as wide as a marble statue is tall."],
	# ---- Sunken Atlantis: Pearl Reef (atlantis_reef) ----
	["kelp_darter", "Kelp Darter", 1, ["atlantis_reef"], 26400, 0.2, 1.5, 0.22, "any", "any", "4a9a5a", "b8ffb0", 0, "Quick as a ribbon of weed in a current."],
	["coral_pixie", "Coral Pixie", 2, ["atlantis_reef"], 58100, 1.0, 8.0, 0.4, "any", "any", "f08aa8", "ffd0e0", 1, "A speck of pink fire among the branches."],
	["anemone_jester", "Anemone Jester", 3, ["atlantis_reef"], 211200, 4.0, 22.0, 0.58, "day", "any", "f0883a", "ffffff", 2, "Cheerful, striped and never stung."],
	["pearl_triggerfish", "Pearl Triggerfish", 4, ["atlantis_reef"], 792000, 5.0, 30.0, 0.74, "night", "any", "e8e4f0", "80c0d8", 2, "Bites the lure and keeps the pearl."],
	["siren_cuttlefish", "Siren Cuttlefish", 5, ["atlantis_reef"], 5280000, 9.0, 45.0, 0.88, "any", "rain", "a86ad8", "5affd8", 0, "Sings in colour: ripples of purple and teal."],
	["nautilus_king", "Nautilus King", 6, ["atlantis_reef"], 23760000, 90.0, 330.0, 0.96, "night", "any", "f0d8b0", "c88a5a", 3, "Wears a shell older than the city."],
	["mermaid_pike", "Mermaid Pike", 7, ["atlantis_reef"], 68640000, 15.0, 55.0, 0.985, "night", "fog", "3ab0a0", "f8c0e8", 4, "Long, green and strangely graceful."],
	["pearl_leviathan", "Pearl Leviathan", 8, ["atlantis_reef"], 237600000, 350.0, 1000.0, 0.998, "any", "storm", "f8f0ff", "ffd0f0", 4, "Every scale is a pearl. The reef is its shell."],
	# ---- Sunken Atlantis: Abyssal Throne (atlantis_abyss) ----
	["trident_tetra", "Trident Tetra", 1, ["atlantis_abyss"], 48000, 0.2, 1.5, 0.22, "any", "any", "3a5ad8", "ffe060", 0, "Three bright stripes, one for each prong."],
	["throne_loach", "Throne Loach", 2, ["atlantis_abyss"], 105600, 1.0, 8.0, 0.4, "any", "any", "4a4a6a", "c8b0ff", 1, "Hides under the great seat of the old king."],
	["gilded_anglerfish", "Gilded Anglerfish", 3, ["atlantis_abyss"], 384000, 4.0, 22.0, 0.58, "day", "any", "2a3a5a", "ffd24a", 2, "Its lure is a tiny golden crown."],
	["tidecaller_barracuda", "Tidecaller Barracuda", 4, ["atlantis_abyss"], 1440000, 5.0, 30.0, 0.74, "night", "any", "5a7a9a", "a0e8ff", 2, "The water rushes before it strikes."],
	["crown_jellyray", "Crown Jellyray", 5, ["atlantis_abyss"], 9600000, 9.0, 45.0, 0.88, "any", "rain", "6a3aa8", "ff9aff", 0, "Trails a halo of glowing threads."],
	["atlantean_dragonfish", "Atlantean Dragonfish", 6, ["atlantis_abyss"], 43200000, 90.0, 330.0, 0.96, "night", "any", "1a3a8a", "40e0ff", 3, "A river of blue light with teeth."],
	["abyssal_kraken_calf", "Abyssal Kraken Calf", 7, ["atlantis_abyss"], 124800000, 15.0, 55.0, 0.985, "night", "fog", "3a1a4a", "ff6a9a", 4, "Only a calf, and it fills the throne room."],
	["sovereign_of_atlantis", "Sovereign of Atlantis", 8, ["atlantis_abyss"], 432000000, 350.0, 1000.0, 0.998, "any", "storm", "ffe8a0", "8affff", 4, "The last king of the drowned city, in fish form."],
	# ---- cave pool: cave_storm ----
	["thunder_guppy", "Thunder Guppy", 1, ["cave_storm"], 2700, 0.2, 1.5, 0.22, "any", "any", "7a9ad8", "fff06a", 0, "Hums with static in the dark pool."],
	["echo_chub", "Echo Chub", 2, ["cave_storm"], 5700, 1.0, 8.0, 0.4, "any", "storm", "8aa0b8", "e8f4ff", 1, "Every splash comes back twice."],
	["volt_cavefish", "Volt Cavefish", 3, ["cave_storm"], 22500, 4.0, 22.0, 0.58, "any", "any", "e8f0ff", "6ab8ff", 2, "Blind, but it feels your line from across the cave."],
	["grotto_eel", "Grotto Eel", 4, ["cave_storm"], 84000, 5.0, 30.0, 0.74, "night", "any", "3a4a6a", "9ad0ff", 2, "Coils around the pool's sunken rods."],
	["rumble_pike", "Rumble Pike", 5, ["cave_storm"], 600000, 9.0, 45.0, 0.88, "any", "storm", "4a5a7a", "ffe86a", 2, "Shakes the cave when it strikes."],
	["bolt_ray", "Bolt Ray", 6, ["cave_storm"], 2700000, 90.0, 330.0, 0.96, "any", "any", "2f3a5a", "7affff", 3, "Flies through the water like a lightning fork."],
	["cavern_raiju", "Cavern Raiju", 7, ["cave_storm"], 7800000, 15.0, 55.0, 0.985, "night", "any", "1a1a3a", "ffd24a", 4, "A thunder beast that learned to hide underground."],
	["heart_of_thunder", "Heart of Thunder", 8, ["cave_storm"], 27000000, 350.0, 1000.0, 0.998, "any", "storm", "10102a", "66e0ff", 4, "A fish-shaped storm cloud, still rumbling."],
	# ---- cave pool: cave_dune ----
	["tomb_minnow", "Tomb Minnow", 1, ["cave_dune"], 3150, 0.2, 1.5, 0.22, "any", "any", "d8c890", "8a6a3a", 0, "Swims among the offering bowls."],
	["sand_blindfish", "Sand Blindfish", 2, ["cave_dune"], 6650, 1.0, 8.0, 0.4, "day", "any", "e8d8a8", "c8a868", 1, "Pale as the walls of the tomb."],
	["scarab_loach", "Scarab Loach", 3, ["cave_dune"], 26250, 4.0, 22.0, 0.58, "any", "any", "2a4a5a", "e8c24a", 1, "Wears a golden beetle shell."],
	["canopic_catfish", "Canopic Catfish", 4, ["cave_dune"], 98000, 5.0, 30.0, 0.74, "night", "any", "8a7a5a", "ffd24a", 2, "Guards a jar nobody has ever opened."],
	["mummy_eel", "Mummy Eel", 5, ["cave_dune"], 700000, 9.0, 45.0, 0.88, "night", "any", "d8d0b8", "8a7a5a", 2, "Wrapped in pale bands of its own skin."],
	["pharaoh_koi", "Pharaoh Koi", 6, ["cave_dune"], 3150000, 90.0, 330.0, 0.96, "day", "any", "ffd040", "1a3a8a", 0, "A koi in a gold and lapis death mask."],
	["anubis_pike", "Jackal Pike", 7, ["cave_dune"], 9100000, 15.0, 55.0, 0.985, "night", "any", "2a2a2a", "e8c24a", 2, "Long-snouted and watchful."],
	["sun_barque_ray", "Sun Barque Ray", 8, ["cave_dune"], 31500000, 350.0, 1000.0, 0.998, "day", "clear", "ffe08a", "ff7a2a", 3, "Carries the sun across the underworld pool."],
	# ---- cave pool: cave_ghost ----
	["crypt_tetra", "Crypt Tetra", 1, ["cave_ghost"], 3600, 0.2, 1.5, 0.22, "night", "any", "c8f0e8", "6a8a8a", 0, "Glows faintly green."],
	["bone_minnow", "Bone Minnow", 2, ["cave_ghost"], 7600, 1.0, 8.0, 0.4, "any", "fog", "e8e8dc", "b8b8a8", 1, "You can count its ribs."],
	["shroud_catfish", "Shroud Catfish", 3, ["cave_ghost"], 30000, 4.0, 22.0, 0.58, "night", "fog", "8a98a0", "d8f0f0", 2, "Draped in grey like a ghost."],
	["grave_lamprey", "Grave Lamprey", 4, ["cave_ghost"], 112000, 5.0, 30.0, 0.74, "night", "any", "3a4a4a", "8affd0", 2, "Slides out from under the old headstones."],
	["wail_eel", "Wail Eel", 5, ["cave_ghost"], 800000, 9.0, 45.0, 0.88, "night", "fog", "4a5a6a", "aaffee", 2, "Its cry rises from the water at midnight."],
	["lantern_wraith_koi", "Lantern Wraith Koi", 6, ["cave_ghost"], 3600000, 90.0, 330.0, 0.96, "night", "any", "d8fff4", "66ffcc", 0, "Carries a small soul-lantern on its head."],
	["revenant_pike", "Revenant Pike", 7, ["cave_ghost"], 10400000, 15.0, 55.0, 0.985, "night", "any", "1a2a2a", "7affc8", 2, "Came back to bite once more."],
	["death_bloom_ray", "Death Bloom Ray", 8, ["cave_ghost"], 36000000, 350.0, 1000.0, 0.998, "night", "fog", "2a1a3a", "aaff88", 3, "Opens like a night flower in the black water."],
	# ---- cave pool: cave_jungle ----
	["root_guppy", "Root Guppy", 1, ["cave_jungle"], 4050, 0.2, 1.5, 0.22, "any", "any", "6a8a3a", "c8f0a0", 0, "Hides among the roots hanging in the pool."],
	["glow_cave_tetra", "Glow Cave Tetra", 2, ["cave_jungle"], 8550, 1.0, 8.0, 0.4, "any", "rain", "3aff8a", "1a8a3a", 1, "Lit by the moss it eats."],
	["liana_loach", "Liana Loach", 3, ["cave_jungle"], 33750, 4.0, 22.0, 0.58, "any", "any", "4a8a3a", "d8c07a", 1, "Twists like a hanging vine."],
	["temple_arapaima", "Temple Arapaima", 4, ["cave_jungle"], 126000, 5.0, 30.0, 0.74, "day", "any", "8a4a3a", "d8c07a", 4, "Older than the jade steps above."],
	["idol_catfish", "Idol Catfish", 5, ["cave_jungle"], 900000, 9.0, 45.0, 0.88, "night", "any", "58d89a", "2a5a2a", 2, "Carved face, living whiskers."],
	["jaguar_ray", "Jaguar Ray", 6, ["cave_jungle"], 4050000, 90.0, 330.0, 0.96, "night", "any", "d8a030", "3a2a1a", 3, "Spotted wings, silent in the dark."],
	["worldroot_serpent", "Worldroot Serpent", 7, ["cave_jungle"], 11700000, 15.0, 55.0, 0.985, "any", "rain", "2a5a2a", "a8ff6a", 2, "A root that decided to swim."],
	["heart_of_the_forest", "Heart of the Forest", 8, ["cave_jungle"], 40500000, 350.0, 1000.0, 0.998, "day", "rain", "2fa84a", "fff0a0", 4, "Beats once for every tree above."],
	# ---- cave pool: cave_cloud ----
	["drizzle_guppy", "Drizzle Guppy", 1, ["cave_cloud"], 4500, 0.2, 1.5, 0.22, "any", "rain", "c8d8f0", "ffffff", 0, "Drips out of the cave's ceiling."],
	["echo_tetra", "Echo Tetra", 2, ["cave_cloud"], 9500, 1.0, 8.0, 0.4, "any", "any", "e8f0ff", "aac8ff", 1, "A silver thread of sound."],
	["hail_loach", "Hail Loach", 3, ["cave_cloud"], 37500, 4.0, 22.0, 0.58, "any", "storm", "a8c0d8", "ffffff", 1, "Rattles like ice in a cup."],
	["stalactite_pike", "Stalactite Pike", 4, ["cave_cloud"], 140000, 5.0, 30.0, 0.74, "any", "any", "d8e0f0", "8aa0c8", 2, "Hangs head-down in the still water."],
	["rainbow_cavefish", "Rainbow Cavefish", 5, ["cave_cloud"], 1000000, 9.0, 45.0, 0.88, "day", "clear", "ffd8f0", "8ac8ff", 1, "Light from the oculus splits on its scales."],
	["aether_ray", "Aether Ray", 6, ["cave_cloud"], 4500000, 90.0, 330.0, 0.96, "day", "clear", "b8d0ff", "fff8d0", 3, "Glides on air that is not there."],
	["cloudheart_koi", "Cloudheart Koi", 7, ["cave_cloud"], 13000000, 15.0, 55.0, 0.985, "day", "clear", "ffffff", "ffe08a", 0, "A white koi with a gold centre."],
	["silent_sky_whale", "Silent Sky Whale", 8, ["cave_cloud"], 45000000, 350.0, 1000.0, 0.998, "any", "clear", "e8f4ff", "aac8ff", 4, "The smallest whale in the biggest cave."],
	# ---- Stormbreak Isle (storm) ----
	["squall_sprat", "Squall Sprat", 0, ["storm"], 730, 0.05, 0.3, 0.16, "any", "any", "8aa0b8", "d8e4f0", 0, "Rides the whitecaps and hates calm water."],
	["gale_minnow", "Gale Minnow", 0, ["storm"], 750, 0.1, 0.5, 0.22, "any", "storm", "a8c0d8", "ffffff", 0, "Bites hardest when the wind howls."],
	["thunder_perch", "Thunder Perch", 1, ["storm"], 1170, 0.3, 2.0, 0.38, "any", "any", "5a6a8a", "f0d84a", 1, "Rumbles when you lift it out of the water."],
	["tempest_bass", "Tempest Bass", 2, ["storm"], 2470, 3.0, 18.0, 0.55, "any", "storm", "3a4a6a", "9ad0ff", 4, "Fights like the storm it was born in."],
	["lightning_eel", "Lightning Eel", 3, ["storm"], 9750, 4.0, 25.0, 0.72, "night", "any", "2a2a4a", "fff06a", 2, "A crackle of blue sparks runs along its back."],
	["stormcaller_pike", "Stormcaller Pike", 4, ["storm"], 36400, 8.0, 40.0, 0.88, "any", "storm", "4a5a7a", "e8f4ff", 2, "Sailors say it calls the thunder."],
	["thunderhead_marlin", "Thunderhead Marlin", 5, ["storm"], 260000, 80.0, 300.0, 0.97, "any", "storm", "2f3a5a", "ffe86a", 4, "Its bill is a bolt of frozen lightning."],
	["zephyr_wyrm", "Zephyr Wyrm", 6, ["storm"], 1170000, 12.0, 50.0, 0.98, "any", "clear", "b8d8ff", "ffffff", 2, "A wind-dragon that learned to swim."],
	["raijin_carp", "Raijin's Drum Carp", 7, ["storm"], 3380000, 300.0, 900.0, 0.995, "night", "storm", "1a1a3a", "7affff", 1, "Eight drums ring in its scales."],
	["stormbreak_leviathan", "Stormbreak Leviathan", 8, ["storm"], 11700000, 800.0, 2500.0, 0.999, "night", "storm", "10102a", "ff6aff", 4, "The storm is just its breath."],
	# ---- Sunscar Dunes (dune) ----
	["sandgrain_goby", "Sandgrain Goby", 0, ["dune"], 950, 0.05, 0.32, 0.16, "any", "any", "e8d8a8", "c8a868", 0, "Looks exactly like a grain of sand until it moves."],
	["mirage_minnow", "Mirage Minnow", 0, ["dune"], 990, 0.11, 0.53, 0.22, "day", "clear", "ffe8b0", "ffffff", 0, "Shimmers like heat on a hot day."],
	["dune_skipper", "Dune Skipper", 1, ["dune"], 1530, 0.32, 2.12, 0.38, "any", "any", "d8b868", "8a6a3a", 1, "Hops over the sand between the pools."],
	["scarab_catfish", "Scarab Catfish", 2, ["dune"], 3230, 3.18, 19.08, 0.55, "any", "any", "2a4a5a", "e8c24a", 4, "A glossy blue-green shell with golden whiskers."],
	["oasis_sturgeon", "Oasis Sturgeon", 3, ["dune"], 12750, 4.24, 26.5, 0.72, "day", "any", "7a9a6a", "e8d8a0", 4, "Lives where the palms drop their shade."],
	["pharaoh_pike", "Pharaoh Pike", 4, ["dune"], 47600, 8.48, 42.4, 0.88, "day", "clear", "e8c24a", "1a3a8a", 3, "Wears a striped crown of gold and blue."],
	["sunscorch_arowana", "Sunscorch Arowana", 5, ["dune"], 340000, 84.8, 318.0, 0.97, "day", "clear", "ffb030", "fff0a0", 2, "Scales like a hundred little suns."],
	["sphinx_barb", "Gilded Sphinx Barb", 6, ["dune"], 1530000, 12.72, 53.0, 0.98, "night", "clear", "f0d070", "7a5a2a", 1, "Asks a riddle with every blink."],
	["sandstorm_wyrm", "Sandstorm Wyrm", 7, ["dune"], 4420000, 318.0, 954.0, 0.995, "any", "storm", "c8a050", "fff0c0", 2, "Swims through the dunes as easily as water."],
	["eternal_sun_serpent", "Eternal Sun Serpent", 8, ["dune"], 15300000, 848.0, 2650.0, 0.999, "day", "clear", "ffd040", "ff6a2a", 2, "Each sunrise begins on its back."],
	# ---- Wraith Isle (ghost) ----
	["wisp_minnow", "Wisp Minnow", 0, ["ghost"], 1230, 0.06, 0.34, 0.16, "night", "any", "c8f0e8", "8ab8b0", 0, "A tiny pale light that leaves no ripple."],
	["fog_tetra", "Fog Tetra", 0, ["ghost"], 1280, 0.11, 0.56, 0.22, "any", "fog", "b8c8cc", "ffffff", 0, "Only shows up in thick fog."],
	["phantom_perch", "Phantom Perch", 1, ["ghost"], 1980, 0.34, 2.24, 0.38, "night", "any", "8aa8a8", "d8f8f0", 1, "Half there, half not."],
	["banshee_cod", "Banshee Cod", 2, ["ghost"], 4180, 3.36, 20.16, 0.55, "night", "any", "6a7a8a", "c8e8ff", 4, "Wails when it breaks the surface."],
	["lantern_wraith_eel", "Lantern Wraith Eel", 3, ["ghost"], 16500, 4.48, 28.0, 0.72, "night", "fog", "3a5a5a", "8affd0", 2, "Drags a green lantern through the dark."],
	["spectral_pike", "Spectral Pike", 4, ["ghost"], 61600, 8.96, 44.8, 0.88, "night", "any", "a8d8d0", "ffffff", 2, "You can see the reeds through its body."],
	["reaper_ray", "Reaper Ray", 5, ["ghost"], 440000, 89.6, 336.0, 0.97, "night", "fog", "1a2a2a", "aaffee", 3, "Glides like a shroud in the current."],
	["soulglass_koi", "Soulglass Koi", 6, ["ghost"], 1980000, 13.44, 56.0, 0.98, "night", "clear", "d8fff4", "8a8aff", 0, "Carries a tiny glowing soul behind its eyes."],
	["lich_lamprey", "Lich Lamprey", 7, ["ghost"], 5720000, 336.0, 1008.0, 0.995, "night", "fog", "2a3a3a", "66ffcc", 2, "Older than the graveyard it haunts."],
	["hollow_leviathan", "Hollow Leviathan", 8, ["ghost"], 19800000, 896.0, 2800.0, 0.999, "night", "fog", "0a1a1a", "aaffff", 4, "A whale-shaped hole in the night."],
	# ---- Emerald Canopy (jungle) ----
	["leaf_guppy", "Leaf Guppy", 0, ["jungle"], 1570, 0.06, 0.35, 0.16, "any", "any", "6ac86a", "c8f0a0", 0, "Shaped like a floating leaf."],
	["vine_loach", "Vine Loach", 0, ["jungle"], 1620, 0.12, 0.59, 0.22, "any", "rain", "5a8a3a", "b8d890", 0, "Wriggles between the roots."],
	["orchid_tetra", "Orchid Tetra", 1, ["jungle"], 2520, 0.35, 2.36, 0.38, "day", "any", "d86ad8", "ffe0ff", 1, "A purple flash under the lily pads."],
	["jaguar_catfish", "Jaguar Catfish", 2, ["jungle"], 5320, 3.54, 21.24, 0.55, "night", "any", "d8a030", "3a2a1a", 4, "Spotted like the big cat it hunts with."],
	["piranha_queen", "Piranha Queen", 3, ["jungle"], 21000, 4.72, 29.5, 0.72, "any", "rain", "c83a2a", "ffd0a0", 1, "Rules a school of a thousand teeth."],
	["canopy_arowana", "Canopy Arowana", 4, ["jungle"], 78400, 9.44, 47.2, 0.88, "day", "clear", "2fa84a", "ffe86a", 2, "Leaps into the branches after beetles."],
	["emerald_anaconda", "Emerald Anaconda Fish", 5, ["jungle"], 560000, 94.4, 354.0, 0.97, "night", "rain", "1f8a3a", "a8ffb0", 2, "Long as a river and just as green."],
	["jade_dorado", "Jade Dorado", 6, ["jungle"], 2520000, 14.16, 59.0, 0.98, "day", "clear", "58d89a", "fff0a0", 1, "Carved from the temple's own jade."],
	["elder_gar", "Elder Jungle Gar", 7, ["jungle"], 7280000, 354.0, 1062.0, 0.995, "any", "rain", "4a6a2a", "d8c07a", 4, "Has outlived three generations of explorers."],
	["world_tree_leviathan", "World Tree Leviathan", 8, ["jungle"], 25200000, 944.0, 2950.0, 0.999, "day", "rain", "2a5a2a", "a8ff6a", 4, "Roots and scales are the same thing on it."],
	# ---- Cloudreach Isle (cloud) ----
	["mist_minnow", "Mist Minnow", 0, ["cloud"], 1960, 0.06, 0.37, 0.16, "any", "any", "e8f0ff", "b8c8e8", 0, "Drifts like a breath of vapour."],
	["cirrus_tetra", "Cirrus Tetra", 0, ["cloud"], 2030, 0.12, 0.62, 0.22, "day", "clear", "d8e8ff", "ffffff", 0, "Streaked like a thin high cloud."],
	["nimbus_carp", "Nimbus Carp", 1, ["cloud"], 3150, 0.37, 2.48, 0.38, "any", "rain", "8a98b8", "e8f0ff", 1, "A grey puff with a rain-cloud belly."],
	["sky_ray", "Skyray", 2, ["cloud"], 6650, 3.72, 22.32, 0.55, "day", "any", "a8c8f0", "ffffff", 3, "Flaps lazily across the sky-mirror."],
	["cumulus_trout", "Rainbow Cumulus Trout", 3, ["cloud"], 26250, 4.96, 31.0, 0.72, "day", "clear", "ffe8f0", "8ac8ff", 4, "Fluffy white with a rainbow stripe."],
	["zephyr_pike", "Zephyr Pike", 4, ["cloud"], 98000, 9.92, 49.6, 0.88, "any", "clear", "c8e0ff", "ffd0f0", 2, "As quick as a gust."],
	["aether_marlin", "Aether Marlin", 5, ["cloud"], 700000, 99.2, 372.0, 0.97, "day", "clear", "8ab0ff", "fff8d0", 2, "Its bill points at the highest star."],
	["halo_koi", "Halo Koi", 6, ["cloud"], 3150000, 14.88, 62.0, 0.98, "day", "clear", "fffbe8", "ffe08a", 0, "A ring of light hovers above its head."],
	["seraph_arowana", "Seraph Arowana", 7, ["cloud"], 9100000, 372.0, 1116.0, 0.995, "day", "clear", "fff0c0", "aaccff", 1, "Six fins, each one a wing."],
	["celestia_leviathan", "Celestia Leviathan", 8, ["cloud"], 31500000, 992.0, 3100.0, 0.999, "day", "clear", "ffffff", "aac8ff", 4, "The sky itself, rolled up and set swimming."],
]

const _GROW_TIME: Array[float] = [120.0, 180.0, 300.0, 480.0, 720.0, 1200.0, 1800.0, 2400.0, 3600.0]
const _FERTILITY: Array[float] = [0.90, 0.75, 0.55, 0.40, 0.25, 0.12, 0.08, 0.05, 0.03]


static func build() -> Dictionary:
	var out := {}
	for row in _ROWS:
		var f := DataTypes.FishSpecies.new()
		f.id = row[0]
		f.name = row[1]
		f.rarity = row[2]
		var waters: Array[String] = []
		for w in row[3]:
			waters.append(str(w))
		f.waters = waters
		f.price = row[4]
		f.min_w = row[5]
		f.max_w = row[6]
		f.difficulty = row[7]
		f.active = row[8]
		f.weather = row[9]
		f.c1 = Color(row[10])
		f.c2 = Color(row[11])
		f.shape = row[12]
		f.desc = row[13]
		f.grow_time = _GROW_TIME[f.rarity]
		f.fertility = _FERTILITY[f.rarity]
		out[f.id] = f
	return out
