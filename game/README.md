# Infinity Fishing (Godot 4.7 project)

An original, offline, single-player 3D fishing and fish-business game for Android
(landscape, touch controls). Everything is generated in code: terrain, water,
buildings, characters, fish pictures and sound effects. There are no external art or
audio assets, and no accounts or networking.

## What is in the game

| Area | What you can do |
|---|---|
| Fishing | Hold CAST to charge, release to throw, tap HOOK on the bite, then hold REEL in a bar minigame. 8 rods, 4 baits, 50 species across 7 water types, 6 rarities, mutations (shiny, albino, giant, golden, void), weather and day/night change what bites. |
| Collection | Fishdex with caught counts, best weight and variants; backpack with favourites. |
| Breeding | Hatchery tanks: feed, move fish in, pick two compatible parents, fry grow into adults, genes (size, growth, fertility) are inherited, rare mutations and evolution chances, harvest into the backpack. |
| Business | Fish market with customers' orders and demand-based prices, stalls, a cannery with production lines, products (fillets, fishmeal, oil, smoked, canned), wholesale price drift, contracts, warehouse. |
| Cooking | Four station types, 8 recipes with ingredients bought at the General Store; dishes sell for more or give timed fishing buffs. |
| World | Village, cannery district, lake hamlet, river, ocean, 3 islands reached by ferry, permits that unlock waters, 12-minute day, 5 weather types with rain, fog and lightning. |
| Progression | XP and levels (quick levelling: gentle XP curve, all XP doubled), 11 upgrades (backpack, tanks, kitchen, factory lines, assistants...), assistant anglers who fish for you, including while the app is closed. |
| Deep water & piers | The deeper the water you cast into, the rarer the fish (shallow shore: mostly small fish; deep sea: far more rare ones). The **Longer Pier** upgrade (4 levels, +16 m each) extends the village pier out to deep water. Permits and ferry fares were made 3-4x cheaper. |
| Auto fishing | The AUTO button casts, hooks and reels by itself while you stand still (walk, open a menu or tap again to stop). Its catches are capped by your rod and luck (starter rod: common/uncommon only; legendary needs a top rod and lots of luck) and it uses 80 % of your luck. |
| Catch celebration | The fish leaps out of the water to the angler, with a splash that grows with rarity, a pop-in rarity-coloured result card, and for rare catches a light beam, screen flash and camera punch. |
| Exploring | Dirt roads and signposts link the village to a windmill farm, a lighthouse with seagulls, a riverside camp, old ruins and a west-coast hut (with fish stands and talkative NPCs), and 12 hidden treasure chests (light beams mark them) pay coins, bait, pellets, XP and free charms. |
| Island services | Stilt Village, Frostfin Outpost and the Trench Platform each have a Tackle Shop, General Store, Fishing Guild, Hatchery, Kitchen, Cannery Office, Home (rest & save), Fish Stand and Dock Crate. Tanks themselves are shown only in the village; the hatchery panel works anywhere. |
| Longer Pier | One upgrade (4 levels) extends every pier: the village pier, the lake pier and all three island docks, always staying over water. |
| Saving | Autosaves every 10 seconds (and when the app goes to the background), including where you stand, so Continue puts you back on the island or pier you left. Only the latest save and one backup are kept; a damaged save falls back to the backup. |
| More rods | 16 shop rods (Twig to Golden Infinity), each with its own model, plus one secret rod that cannot be bought. |
| New areas | Coral Atoll (reef water, level 11, permit 900) and Ember Isle (volcanic water, level 22, permit 9000): 7 new fish each, ferry fares, and every island service. 64 fish species in total. |
| Island mystery | "The Three Keys", main island only: speak to Hermit Orrin, answer three rune-stone questions by counting things in the world (windmill sails, ruin pillars, market stalls), solve his verses to learn which landmark each key opens, place the keys, and a vault rises with the Relic of the Three Keys: luck, lure and size exactly 3x the best shop rod (control/resilience capped at 100 %). A Mystery Journal appears in the Pause menu. |
| Boat + course line | Buy a boat for $2,000 in the Ferry panel. It moors at the dock you are at (6 docks). Board it from the pier, then sail freely (no fares, shore blocks you, no casting while sailing). Docking at an island still needs that island's permit. In the Ferry panel, boat owners get **Navigate** (a golden dotted line, a light pillar at the destination and a "Course" text with distance/direction) and **Instant** (the free instant ferry). Arriving clears the line. You can **fish from the boat**: hold CAST as usual; the boat holds still while the line is out. Not yet tested by hand on a phone. |
| Late islands | Blossom Isle (permit $10,000, level 26), Crystal Isle ($11,500, level 30) and Starfall Isle ($13,000, level 34): each is a big island with a ring of shops, its own fishing water and 9-10 fish species, with scenery (torii gate, pagoda hill and cherry-blossom grove / glowing crystal field, Great Crystal and crystal arch / marble star temple, obelisks and a floating golden ring). Starfall Isle is the biggest island (a wide plain with an observatory hill). The world is now 1280 m across. |
| Five outer islands | In the outer corners of the world, each with a ring of shops (tackle, general store, guild, hatchery, kitchen, factory, rest, market, crates, ferry), its own fishing water, **10 species from Common to Cosmic** and its own scenery. Ferry fare + permit from the Fishing Guild (max level is 40, so the levels are 36-40): **Stormbreak Isle** (level 36, $15,000, lightning rods, black spires, Storm Beacon, endless rain), **Sunscar Dunes** (37, $17,000, dunes, palms, Sun Pyramid), **Wraith Isle** (38, $19,000, graveyard, ghost lanterns, crypt, fog), **Emerald Canopy** (39, $21,000, jungle, World Tree, jade temple), **Cloudreach Isle** (40, $24,000, floating stones, white pillars, Sky Gate). Fish pay more than Starfall's (x1.3 up to x3.5). They also count in the collection, assistants and minimap. Their fish bite times/weather are listed in the collection; Legendary and Mythic bite here with high luck. |
| Rarity tiers | Three tiers above Mythic: **Celestial**, **Divine** and **Cosmic** (35 new fish, 99 in total). Legendary and Mythic are much easier to catch (about 1 in 6 casts for a Legendary and 1 in 15 for a Mythic with a decent rod in mid-depth water on Starfall, measured by test; a night/day or weather mismatch no longer shuts a Legendary out, and every tier has the same chance in every water) and a **bad-luck protection** raises the odds with every cast that gives no Legendary / no Mythic (resets when one bites, manual casts only); Celestial, Divine and Cosmic are much rarer than Mythic. Auto fishing is still capped at Legendary, so the top tiers need manual fishing. |
| Catch cinematics | Every catch of Mythic or above plays a full-screen cinematic with its own look (crimson lightning storm / starry aurora sky / golden light column / swirling galaxy with a black hole), a dark-silhouette build-up, a flash and the reveal. A **Skip** button is always on screen, and Settings > Controls has a switch to turn the cinematics off. Legendary and below keep the normal catch card. |
| Cast range cap | No rod can cast further than 48 m (the best shop rod's range), including the secret relic rod, so a cast never reaches the far-off water of another island. |
| New rods and baits | Five rods past the Golden Infinity Rod (Blossom Lance, Prism Spire, Starfall Lance, Nova Caster, Cosmos Weaver; levels 27-39, $240,000 to $1,200,000; luck up to +560 %) and six new baits (Blossom Nectar, Prism Larva, Moonlight Lure, Stardust Bait, Void Pearl Bait, Cosmic Chum; up to +500 % luck). Cast range stays capped at 48 m. |
| Starfall Vigil (mystery 2) | Astra the stargazer (observatory hill on Starfall Isle) sends you to three shard stones, one on each late island (Blossom: count the pagoda roofs, Crystal: count the prism pillars around the Great Crystal, Starfall: count the temple columns). Then place the three shards on the altar of the Star Temple in the order of her verse (a wrong order resets the altar, nothing is lost). Reward: the secret **Heart of the Cosmos** charm (+200 % luck, fish 40 % slower), the best charm in the game. It is listed in the Mystery Journal (Pause menu). |
| Bag and speed upgrades | Fishing Guild upgrades: **Bigger Backpack** now goes to level 16 (+8 slots each), new **Expedition Pack** (+25 slots per level, 8 levels, level 22) and **Ice Cooler** (+60 slots per level, 5 levels, level 30); **Light Boots** (+6 % walk and run speed per level, 10 levels), **Sprint Training** (+5 % running per level, 5 levels) and **Swim Fins** (+8 % swimming per level, 5 levels); Warehouse goes to level 14. Full bag, full boots and full sprint training measured in the e2e test: walking 7 -> 11.2 m/s, running 12 -> 22.2 m/s. Fish lists in the backpack, market and factory show 40 rows at a time with a "Show more" button, so a 500-slot bag stays usable. |
| High luck (1000%+) and the Luck tab | The HUD always shows your total luck (under the rod and bait). **Backpack -> Luck** shows where it comes from and the exact odds of every rarity for a cast (same maths as the real cast). From **1000 % luck** (fading in over 900-1000 %) Common and Uncommon almost never bite (about 2 % together) and Legendary and Mythic each become about a third of all catches; more luck up to 2000 % also raises Celestial, Divine and Cosmic. Legendary and above no longer care about the time of day (a night-only Mythic bites at noon too). Measured in tests: a relic rod with the best bait gives about 38 % Mythic. A water with no Mythic species (shore and river) never gives one; the Luck tab says so. |
| Perks | Every level gives **10 perk points** (level 40 = 390). Points are worked out from your level, so an existing save gets all the points it should have the first time it loads the new version (a level-12 player has 110). Spend them in **Pause menu -> Perks** (3 tabs): Fishing (Fortune +5 % luck, Quick Bite, Steady Hands, Strong Line, Big Catch, Far Caster, Lucky Strain), Player (Fleet Foot, Strong Swimmer, Deep Pockets) and Business (Haggler, Quick Study, Storekeeper). Ranks 1-4 of a perk cost 1 point, 5-8 cost 2, 9-12 cost 3 and so on, so the last ranks are dear and you cannot max everything. Reset gives every point back for free (asks twice). Perk luck shows in the Luck tab. |
| Auto fishing and late charms | Auto fishing still reaches Legendary on luck alone, but a rod that is itself strong enough lifts the cap: Blossom/Prism rod -> **Mythic**, Starlance -> **Celestial**, Nova -> **Divine**, Cosmos Weaver and the relic rod -> **Cosmic** (auto uses 80 % of your luck, no bad-luck protection). Five new shop charms (levels 26-38): Petal Talisman, Eye of the Prism (best shop calm), Astral Compass, Nova Core and Eternity Knot (best shop luck, 1.9). The secret Heart of the Cosmos is still the best. |
| Drowned Regalia (mystery 3) | **Maren the Tidecaller** waits on the Trench Platform (ferry; a notice near the village pier points to her; a golden beam marks her). She tells you the Drowned King's regalia lies in five waters and gives a riddle for each piece (arctic: Frozen Crown, reef: Coral Trident, Ember Isle: Ember Seal, swamp: Bog Chalice, deep: Abyssal Pearl). After you accept, every bite in the right water (manual or auto) has a **40 %** chance to bring up that piece instead of a fish, and every miss adds 15 % to the next chance, so a piece comes by the 5th bite at the latest. With all five, Maren forges them at any time of day and gives **Regalia of the Drowned King**: a rod 500 % better (6x luck, lure and size) than the best shop rod (the first mystery's relic is 200 % better). Steps are in the Mystery Journal. |
| Charm Belt | Fishing Guild upgrade: +1 charm you can wear at once per level, 5 levels (3 slots to start, 8 at most; calm is still capped at 50 %). |
| Rebirth | **Pause menu -> Rebirth** (asks twice). Needs level 20 and a toll (200,000 x (rebirths+1)^1.7, about 200k for the first, rising each time); up to **30 rebirths**. It takes **only the toll** from your money, the rest of your money stays. You **lose** every Fishing Guild money upgrade (bag, boots, belt, factory, tanks...); empty extra tanks/factory lines disappear, one that still holds fish or a job stays until emptied. You **keep** level, perks, rods, charms, baits, permits, fish, collection and mysteries. You **gain**, permanently: **luck** +250 % per rebirth up to rebirth 20 (+5000 %), then +300 % per rebirth (rebirth 30 = +8000 %); and **every fish worth more**: x4 after the first rebirth, rising to x8 at rebirth 20, then **x10 for the last 10 rebirths (21-30)** (double the first version). The bonuses are worked out from your rebirth count, so rebirths you already did get the new values automatically (money already lost in earlier rebirths is not given back). Applies to market, factory, kitchen and every other use of fish value; luck shows in the Luck tab. |
| Island caves | Each of the 5 outer islands has a **walk-in cave** (rock dome with an open skylight and a glowing pool): Thunder Grotto, Scarab Tomb, Catacomb Pool, Root Cavern, Sky Cavern. Each pool has **8 exclusive fish** (rarity 1-8, worth 3-5x normal) and needs that island's permit; casting inside a cave only reaches the cave's own pool. On a **high ledge** in every cave stands a chest holding **one exclusive rod and one exclusive charm** (not sold anywhere): Thunderbolt/Stormglass, Sunspear/Scarab Amulet, Wraithlight/Soul Lantern, Worldroot/Jade Idol, Aether/Cloudheart. Ledges are 2.2, 3.0, 3.4, 5.0 and 7.0 m up; a normal jump reaches 1.5 m. |
| Jump upgrades | Fishing Guild: **Spring Boots** (+6 % jump power per level, 10 levels; height grows with the square) and **Air Steps** (1 extra mid-air jump per level, 2 levels). Perk **Leaper** (+3 % jump power per rank, 10). Needed: Thunder Grotto Spring Boots 5, Scarab Tomb 8, Catacomb 10 (or Air Steps + some boots), Root Cavern Boots 8 + Air Steps 1, Sky Cavern Boots 6 + Air Steps 2. Rebirth resets the two upgrades (they are money upgrades) but not the Leaper perk or chests already opened. |
| App icon | New launcher icon (a golden fish leaping through a glowing infinity sign at sunset) with proper Android adaptive and themed-icon layers (`game/icons/`). |
| Smoothness | Panels no longer rebuild every tick (this caused the freeze after feeding a tank), far NPCs/labels are skipped, menus render at half resolution, and **adaptive resolution** lowers the 3D resolution automatically if the frame rate drops (Settings > Graphics). |
| Charms | 10 charms sold in the Tackle Shop (Charms tab): **Luck** charms make rarer fish bite, **Calm** charms slow the fish in the reel bar (and shorten its dashes). Wear up to 3 at once (shop or Backpack > Gear); luck adds to rod/bait/food luck, total calm is capped at 50 % so the fight never becomes trivial. Owned and worn charms are saved. |
| Movement | Faster walk/run (7 / 12 m/s) and higher jump, snappier acceleration, steeper banks can be climbed, and short jump forgiveness (coyote time + input buffer). You can **swim** in the lake, the river and the shallow sea around the main island, so nothing on the main island is blocked; swimming has its own animation, splash sounds and ripple. The open ocean and the other islands are still reachable only by ferry. |
| Visuals | All art is generated in code (no external assets): shaded terrain with grass/sand/rock detail and wet shorelines, depth-tinted animated water with foam, sun glints and sky reflection, a sky shader with sun/moon and drifting clouds, wind-swaying trees and grass, detailed houses with lit windows at night, a hull-lofted fishing boat that bobs, a smooth-shaded character with a face, 8 distinct rod models (reel, guides, glowing trims on the top rods), richly patterned fish, bobber ripples. The Low graphics preset switches to flat water, cheap ground and a plain sky. |
| Android | Floating joystick, camera drag pad, context action button, multi-touch, left-handed layout, pause menu, auto-save (every 45 s and when the app is paused or closed), Low/Medium/High presets and individual graphics options. |

## Controls

Touch: left side = joystick, right side drag = camera, big button = CAST / RELEASE / HOOK / REEL,
USE appears next to buildings, boats and beds. On a desktop: WASD or arrows to move, mouse drag to look, Space to jump, Shift to run, F to cast/hook/reel (hold), E to use, I or Tab for the backpack, Esc for the menu.

## Project layout

```
game/
  project.godot, export_presets.cfg      Godot project + Android export preset
  scenes/main.tscn                       boots scripts/main.gd (menu -> loading -> session)
  scripts/autoload/                      Data, Game (state), Clock, Settings, Sfx, Save
  scripts/data/                          fish, gear, food, world tables (plain data)
  scripts/systems/                       Hatchery, Kitchen, Factory, Economy, Assistants, FishLogic, ReelMinigame (no scene code)
  scripts/world/                         terrain, water, village builder, props, sky, weather, NPCs
  scripts/player/                        player + fishing controller
  scripts/ui/                            touch controls, HUD, panels, menu
  shaders/                               water + star shaders
  tests/                                 automated tests (see below)
```

Game rules live in `scripts/systems/` and operate on `Game` state, so they are tested without any scenes.

## Tests

```bash
godot --headless --path game --import                        # once, builds the class cache
godot --headless --path game -s res://tests/run_tests.gd      # unit/system tests (~640 checks)
godot --headless --path game res://tests/e2e_play.tscn        # scripted play-through (~80 checks)
```

* `test_compile` loads every script (a parse error otherwise breaks things silently).
* `test_logic`, `test_terrain`, `test_systems` cover data integrity, drop-rate and value maths, the reel minigame, terrain/water layout, breeding, cooking, processing, orders, assistants and the save round-trip.
* `e2e_play` starts the real main scene, creates a new game and drives the on-screen controls with simulated touch events: joystick, camera drag, swimming across the lake, cast, bite, hook, reel, catch, all panels, buying a charm in the shop, a purchase, resting, save/load, ferry travel and back to the menu.
* `tests/render_world.gd` is a developer tool that saves screenshots of the world (needs a renderer, e.g. xvfb).

## Building the APK

The repository's original Gradle/Kotlin workflow (`.github/workflows/android.yml`) is untouched; it cannot export Godot
projects. The Godot build is a separate workflow, `.github/workflows/godot-android.yml`:

1. Installs Godot 4.7 and its export templates and the Android SDK/NDK (`tools/ci/`).
2. Runs both test suites; the build fails if any test fails.
3. Exports a debug APK signed with the fixed debug key in `tools/ci/debug.keystore` (committed on purpose; it only signs test builds) and sets `version/code` from the run number, so each new build installs as an update over the previous one and keeps your save. (A build signed with an older, random key must be uninstalled once.) The APK is uploaded as the **`infinity-fishing-debug-apk`** artifact (Actions run page -> Artifacts).
4. On a `v*` tag, if the existing signing secrets are present, it also builds a signed release APK (`infinity-fishing-release-apk`) and attaches it to the release.

Dev screenshot tools (not part of the test suite): `tests/render_world.gd` (world views by day/night/weather) and `tests/render_gallery.gd` (close-ups of fish, rods, people, boat, houses, trees), both run with `xvfb-run godot --rendering-driver opengl3 ... -s res://tests/<tool>.gd -- <out dir>`.

## Honest status

* Verified here: all logic and flows above, via the tests, with the real game running on desktop (software OpenGL) and screenshots reviewed at 16:9 and 20:9.
* Not verified here: the actual APK export (the build sandbox cannot reach the Android SDK host; it is only proven when the GitHub Actions run succeeds), and anything on a physical phone: real touch feel, frame rate, thermal behaviour, GPU shader compilation, audio output, vibration and the Android back button. Expect to tune joystick size, button placement and graphics presets after trying it on a device.
* Settings that depend on the GPU (render scale, MSAA, shadows, view distance, density) take effect immediately but their effect on a real phone's frame rate has not been measured.
