# Roguelike - Cross-Platform Godot 4

Turn-based dungeon roguelike that runs on Windows / macOS / Linux / Web / Android / iOS from one Godot 4 codebase.

## Open in Godot
1. Open Godot 4.4+ (you installed 4.7.1 - perfect)
2. Import -> Browse -> select `/Users/sarahangeli/roguelike/project.godot`
3. Press ▶ Play (or F5)

> Tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit` (works with Godot 4.7.1 on this Mac now).

## Controls (all platforms)
- **Keyboard**: Arrow keys / WASD to move, Space / . to wait a turn, R to restart
- **Gamepad**: D-Pad / Left Stick to move, any face button to wait
- **Touch / Mouse**: Tap a neighboring tile to move there, tap player to wait. On-screen D-pad (bottom right) also works on mobile/web

## World Map campaign (hex war)
- **This is the main mode:** Main menu -> **New Game** opens the map chooser: **World**, **Europe**, **Byzantium**, **East Asia**, **North America**, **British Isles**, **Bering Strait** or **Balkans**. Every map has all 8 nations starting from real cities; only the world map wraps east-west. **Resume** continues a saved campaign on its own map.
- **Terrain:** non-flying units standing on mountain hexes take 1 less damage from every hit. Any unit in a forest (jungle hex) takes 2 less damage from flying attackers (`MOUNTAIN_COVER`, `FOREST_COVER`). Neither can bring a hit below 1 damage. Buildings, walls included, can't be placed on mountains; mountain hexes don't glow when a building is selected, and the AI skips them too.
- **Ruins and wasteland** (`MapWar.scars`, saved with the game): a destroyed building leaves **ruins** on its hex (rubble on the map). Non-flying units standing in ruins take 2 less damage from every hit, never below 1 (`RUINS_COVER`; the round report's -Ruins column). Building there again clears them. A Nuke turns the 7 hexes at its heart into **nuclear wasteland** (a radiation sign on the map): any unit that starts its nation's turn there loses 3 HP (`FALLOUT_DAMAGE`, logged as Fallout), and is lost at 0, costing its nation no HP. The wasteland never clears. The AI avoids parking on wasteland and likes ruins for cover (`w_waste`, `w_ruins`). Hover a hex to see which it is.
- The map is Earth on a 90x40 hex grid generated from real coastlines (pointy-top hexes, odd rows offset half a hex; every hex has 6 neighbors, and the map wraps east-west at the Bering Strait). Capitals sit at their real locations. Pick your nation in the chooser first.
- Maps are data files (`Assets/Maps/<id>.json`). Regenerate them with `python3 tools/make_world.py` (or `... make_world.py europe` for one map); each map's bounds, grid size and faction-to-city assignments are set in the `MAPS` table there. It uses Natural Earth's public-domain 1:110m land polygons, cached in `tools/data/`, samples 7 points per hex so thin islands survive, assigns terrain from climate and mountain boxes, and bridges narrow straits (Dover, Korea, Indonesia) so every capital is reachable. A map can add its own `mountains`/`deserts`/`forests` boxes, replace the shared regional ranges with `regional_mountains` (the Balkans follow their real ranges this way), and move the snow line with `snow_lat` (the Bering Strait uses the Arctic Circle). Longitudes may run past 180 so a map can straddle the date line. Far islands such as New Zealand and Antarctica stay unclaimed wilderness. Saves made on an older map layout restart the campaign.
- **The map is the battlefield.** Turns go one nation at a time: you first, then every AI nation. On its turn a nation collects income (Money/Bio from its buildings on the map), pays **upkeep** for its army, draws back up to 10 cards, deploys cards onto its own empty hexes, and then every one of its units fires.
- **Targeting:** every enemy card is a target, and so is every enemy nation's **capital flag**. Damage to a flag goes straight to that nation's HP, and each flag shows an HP bar. Units without Range hit the closest target **within 4 hexes** (hex distance), 2 from a boat. Units with Range reach **8 hexes** (6 from a boat): they find the closest enemy nation within reach and hit a random one of its targets there (any of its cards or its flag). A unit with nothing in range doesn't fire, and its hover card says so (`MELEE_RANGE`/`RANGED_RANGE`, `MapWar.attack_range`).
- Card rules carry over from battles: Rocket Launcher/Howitzer fire 4 times, Special Ops x2 vs ground, Anti Aircraft x3 vs flying, Flying takes half from non-ranged, Barracks give +2 to adjacent units, units firing from their own nation's land deal +1 per shot (home ground: not from enemy land, unclaimed land or the sea; `HOME_BONUS`), **flanked units take more from every hit** (see Flanking below), Interceptors block 75% of ranged/flying hits on their nation's cards within **3 hexes** (the nearest one blocks; rounded at random in proportion, never below 1 damage, and only an actual block costs the Interceptor 2 HP and 6 Money; `INTERCEPT_SHARE`, `INTERCEPTOR_RANGE`; click any Interceptor to see its range and the cards it covers), Fighter and Bomber Jets splash, and each Corporation on the map cuts the Money cost of your cards by 20% (they stack). Every card's description (its `SpecialEffect`, shown on hover cards with [terms] highlighted) explains what it does on the map.
- A destroyed card costs its owner HP equal to its BioCost. **A nation at 0 HP cedes border hexes** (1 per 10 HP the victor has left; **x2 if it fields fewer than 3 units, x4 if it has no units on the map**, which the nation list marks with a red "2x"/"4x") to whoever damaged it most, loses the cards on those hexes, then rebuilds to full HP. This happens the moment its HP hits 0, even in the middle of an enemy attack: its flag re-forms at full HP on its new hex, so later shots in that attack never pound a flag that is already down. Conquest takes hexes ring by ring outward from the old border, so fronts advance evenly instead of thin wedges driving inland. A winner that doesn't border the loser (overseas) lands on the loser's hexes nearest its own land across the sea, then spreads out from that beachhead. Hold every claimed hex to win; lose your last hex and you're out.
- **Flags:** each flag keeps a hex to itself (no cards on it). When a nation loses its flag hex, the flag falls back to the free hex nearest the center of its remaining land.
- **Starting territories:** Corporate Troops hold North America (capital San Francisco). Peace Keepers hold South America (Rio de Janeiro) and Australia (a second base at Sydney). Horde holds Russia and East China (a second base at Beijing), including Korea and Japan. Fundamentalists sit in West Africa (Timbuktu), and Coalition Army holds all of Europe. They are set by lat/lon claim boxes plus extra seed cities in the `MAPS` table of `tools/make_world.py`. Unclaimed land goes to the nearest nation without crossing between the Americas and the rest of the world. Corporate Troops meet Horde at the Bering land bridge. A Sulawesi-New Guinea bridge makes Australia reachable over land.
- **Modifiers apply immediately:** a bought modifier (yours or an AI's) changes max HP on every card that nation already has on the map, buildings included. Current HP moves by the same amount, and floating numbers show the change. A unit never drops below 1 HP from a modifier. The player card's **Modifiers** row shows an animated badge for each modifier you own (hover it to see its effect), and hovering a nation in the list or its flag on the map lists its modifiers. The nations list is sorted by hex count (most first); eliminated nations drop to the bottom.
- **Upkeep:** each turn a nation pays for its units on the map, their MoneyCost out of its Money and their BioCost out of its Bio, rounded on the totals and never below 0. Buildings cost nothing to keep. It works like a **progressive tax**: the 1st unit pays 10% of its cost (`UPKEEP_RATE`), and each further unit pays 1% more (`UPKEEP_RAMP`): the 2nd 11%, the 3rd 12%, up to 50% from the 41st unit on (`UPKEEP_MAX`). A unit only pays its own bracket, so adding one never makes the others dearer. In your favour, your most expensive units fill the cheapest brackets, with Money and Bio each sorted on their own, which is the lowest bill any order gives. For example, 10 Infantry (5 Money, 15 Bio each) cost 7 Money and 22 Bio a turn, 20 cost 19 and 58, and 30 cost 37 and 110. The Bio and Money gauge tooltips show your upkeep and the bracket your next unit would pay, the round report lists it, and the battle log notes what you paid (`MapWar.upkeep`/`progressive_upkeep`/`upkeep_bracket`).
- **Your piles:** the Draw, Discard and Graveyard buttons in the side panel (with their counts) open your own draw pile, discard pile and graveyard. Cards are grouped by name with art, stats and costs, and hovering one shows its card. The draw pile is listed alphabetically, so its order stays a secret; Esc or Close shuts it. Only your own piles can be viewed.
- **Influence and Shop:** every hex a nation takes in a collapse earns it **2.5 Influence** (rounded on each collapse's total), and **destroying an enemy building** earns its attacker a third of that building's Influence price (rounded; for example 10 for a Barracks or an Interceptor, 2 for a Wall; `BUILDING_BOUNTY`). Every nation gets **at least 5 Influence a turn**: at the start of its turn, whatever it earned since its last turn is topped up to 5 (`MIN_INFLUENCE_PER_TURN`; the round report lists the top-up). Yours is shown by the counter next to the pixel HP/Bio/Money gauges (each gauge shows next turn's income, after upkeep; red when upkeep outweighs it). **Every nation has its own shop**, restocked at the start of its turn. Its 5 card slots are drawn with odds matching that nation's starting deck (10 Infantry + 5 Tanks means each slot is Infantry 2/3 and Tank 1/3 of the time), plus 3 random modifiers it doesn't own yet. Modifiers cost 4x their listed base price (`Modifier.PRICE_MULT`), for example Conscription 140 and Advanced Robotics 240. Your **Shop** button shows the odds, sells cards and modifiers for Influence, and removes one card from your deck for 25 per turn; bought cards are drawn next. **AI nations shop too**, before deploying: a random affordable modifier, then the priciest cards they can afford. The battle log lists what they buy.
- **Support effects on the map:** a Barracks sends golden hex ripples over the ring it covers, and units there get a spinning gold ring and chevrons; when they fire, a golden burst shows the +2. Cards covered by an Interceptor wear a cyan hex shield. When part of a hit is blocked, the Interceptor launches a counter-missile (a little rocket with a smoke trail) and a honeycomb shield flashes over the target.
- **Flanking:** a unit hemmed in by enemy units takes extra damage from every hit; only the highest tier applies. Enemy units of any other nation count (buildings and flags don't), and buildings never take the penalty. Red arrows point in at a flanked unit (2, 4 or 6 of them), its hover card names the tier, and the round report has a +Flanked column. The AI avoids stepping into a pincer (`MapWar.flank_at`, `FLANK_*`).

  | Tier | Enemy units next to it | Extra damage per hit |
  |---|---|---|
  | Flanked | on two opposite sides | +1 |
  | Surrounded | 4 or 5 of its 6 neighbours | +2 |
  | Encircled | all 6 neighbours | +4 |

- **Hospitals** (building: 25 HP, no income, 25 Money, 30 Bio, 30 Influence; `Classes/Cards/Hospital.gd`). At the start of your turn, each of your units within **2 hexes** of a Hospital regains **3 HP**, never above its maximum (`HOSPITAL_RANGE`, `HOSPITAL_HEAL`).
  - Several Hospitals don't stack, buildings aren't repaired, and fallout is taken first, so a unit the wasteland kills isn't revived.
  - Built like other buildings (within 5 hexes of your flag or buildings, or 2 of your Infantry, not on mountains).
  - On the map a Hospital sends out a slow green pulse to the edge of its reach, and healed units show a green +3 (logged under "Hospitals"). Click any Hospital to see the hexes it heals and how many units there are hurt; hovering a unit in range says so.
  - Starting decks: Peace Keepers 2, State Troops 1, Coalition Army 1 (their shops offer them).
  - The AI builds them a few hexes behind its front, where its units (hurt ones above all) gather, and its hurt units move into their reach (`w_hospital`).
- **Missiles and Nukes** (one-use items, `Classes/Cards/Item.gd`): bought with Influence and drawn into your hand like other cards, but **fired** instead of placed. Pick one to light every hex it can reach in orange, with your launch sites ringed. Hover a target to see the blast in red and what it would hit (and whether an enemy Interceptor covers it), then click to fire. It flies from your nearest launch site in range, explodes, and goes to your graveyard. Every **enemy** card and enemy flag in the blast takes the damage (your own cards are spared; mountain, forest and ruins cover apply).
  - **Missile:** 30 Money, 60 Influence. 6 damage within 1 hex (7 hexes). Fired from your Barracks (6 hexes), Interceptors (8) or Airports (12).
  - **Nuke:** 120 Money, 240 Influence. 20 damage where it lands, 3 less for every hex of distance (17, 14, 11, then 8 at 4 hexes; `Item.Falloff`), a mushroom cloud, and nuclear wasteland on the 7 hexes at its heart. Dropped by your Bomber Jets (8 hexes).
  - **Interception:** an enemy Interceptor within 3 hexes of the target (whose nation has 6 Money) shoots either down to **half damage** (halved after the Nuke's falloff, never below 1), for its usual 2 HP and 6 Money.
  - **Starting stock** (shuffled into the draw pile; map wars only, `MapWar.STARTING_ITEMS`): Coalition Army 1 Nuke + 3 Missiles, Corporate Troops 2 + 5, Horde 3 + 2, State Troops 2 Missiles. Those nations' shops offer them too.
  - **The AI fires them** on its turn, before it deploys, at the target worth the most: damage done, kills, flag hits; for a Nuke, its own units left in the fallout count against (`ai_pick_item`, `ITEM_FIRE_SCORE`). Holding one it can't pay for yet, with a target worth it in reach, it keeps that Money back instead of spending it. Watch their shots unless they skip fights you're not in.
- **Air power:** an **Airport** (building: 25 HP, 25 Money, 15 Bio, 50 Influence) is the home base of your air force; click one on the map to see its 12-hex range and the jets it covers. While placing an Airport, hovering a hex previews the range it would give from there, and picking a Fighter Jet to move shows your Airports' combined range in blue next to its attack range. Clicking an opponent's Airport or Fighter Jet works the same way: its Airports' range in blue (Airports ringed), and for a jet what it can hit in red, with a note if it is stranded. **Fighter Jets** (14 HP, 3 damage, no Range, splash; 45 Money, 10 Bio, 50 Influence) and **Bomber Jets** are built only at Airports, within 2 hexes of one (not near the flag, a Factory or a Corporation). Fighter Jets can only fly to hexes within 12 hexes of one of your Airports (`AIRPORT_RANGE`). A jet left out of range (its Airport destroyed) loses 2 HP at the start of each of its nation's turns until it flies back into range or crashes; a crash costs the nation no HP (`JET_ATTRITION`). A stranded jet may fly anywhere it can reach, to find an Airport. **Bomber Jets** (8 HP, 4 damage, Range, flying, splash; 50 Money, 15 Bio, 60 Influence) don't need an Airport, but within 12 hexes of one of theirs they take 1 less damage from every hit (`BOMBER_AIRPORT_COVER`; the round report's -Airports column). Every nation with Fighter Jets has 2 Airports in its deck (the Coalition 3), so they show up in its shop too; the Horde has 3 Bomber Jets, the Coalition and the Corporate Troops 2 each. Story chapters that place Fighter Jets as set pieces put an Airport beside them. Hover a jet to see whether it is in range; picking a Fighter Jet card lights only hexes in range of your Airports. **Advanced Robotics** now gives Range to flying units only, and its +5 Money applies to flying units.
- **Deploy zones:** everything goes on free hexes of your own land, near what supports it. A **building** (Walls included) must be within 5 hexes of your flag or one of your standing buildings (`BUILD_RADIUS`), or within 2 hexes of one of your Infantry, your builders (`BUILD_INFANTRY_RADIUS`). Settlements grow out from what you already hold, or follow your troops. A **unit** must be summoned within 2 hexes (`DEPLOY_RADIUS`) of your flag or of one of your standing buildings that raises it:

  | Unit | Deploy within 2 hexes of your flag or... |
  |---|---|
  | People: BioCost ≥ MoneyCost (Infantry, Special Ops) | a Housing or a Barracks |
  | Flying machines: MoneyCost > BioCost (Drone) | a Corporation, a Factory or an Airport |
  | Fighter Jets and Bomber Jets | an **Airport** only (not the flag) |
  | Ground machines: MoneyCost > BioCost (Tank, Artilery, Howitzer, Rocket Launcher, Anti Aircraft) | a Factory |

  Picking a card tints the land where it can go in green, with a gold ring on each flag, building or Infantry it can be placed near; a hex outside says why. A destroyed building stops counting. The AI follows the same rule and builds its economy first. Starting cards are laid out buildings first, and a starting unit with no room goes back into the deck. Story set pieces and reinforcements are placed by their chapter and ignore the zones (`MapWar.deploy_anchors`/`deploy_hexes`/`can_place`).
- **Moving units:** units can move each turn, across borders and over the sea. Click one of your units to light up the hexes it can reach, then click one to walk it there; moves left carry over within the turn, and Esc cancels.
  - **Bulk moves:** drag a box over your units with the left mouse button to pick them (a new box replaces the pick; Shift+drag adds to it), or Shift+click them one by one (Shift+click again drops one), then click any hex. Each unit marches towards it as far as its moves allow: the ones already nearest go first and take the hexes closest to it, so the group fans out around the spot instead of queueing, and a unit that can't get any closer stays put. Hovering a hex previews the result (a dotted line to each unit's end hex). The group stays picked so you can march on; a plain click on another unit picks just that one, and Esc drops the selection (`MapWar.move_group`/`plan_group`).
  - **Enemy ranges:** clicking any enemy unit shows its attack range from where it stands (red for melee, blue for ranged), red brackets on everything it can hit, and a line saying how many of your cards, and whether your flag, it can reach. An enemy Fighter Jet also shows its Airports' range. Click elsewhere or Esc to hide it.
  - **Range display:** a picked unit shows where it can shoot as a tinted zone with a thick rim and a white dashed stripe: red for melee (4 hexes), blue for ranged (8). Every enemy card or flag inside gets red corner brackets. While you hover a hex it could move to, the zone previews its range from there. A picked group shows the combined zones, previewed from where the bulk move would leave them (`range_zones`/`range_targets` in `scripts/world_map_view.gd`, `MapWar.hexes_within`/`targets_in_range`).

  | Unit | Hexes per turn |
  |---|---|
  | Flying | 6 |
  | Ranged (including range from modifiers) | 3 |
  | BioCost below MoneyCost (Tanks, AA...) | 4 |
  | Everything else (Infantry...) | 5 |

  The first rule that applies wins, so flying beats ranged. Units cross borders. They can stop on any free hex in play: their own land, another nation's land, unclaimed land, or the sea, where ground units ride a boat in their nation's colour. Boats are slow and exposed: a ground unit at sea has 2 hexes less attack range (melee 2, ranged 6; `SEA_RANGE_PENALTY`) and takes +1 damage from every hit (`SEA_DAMAGE_PENALTY`, the +In boat column in the round report), and the AI avoids parking its units in boats. Boarding (a step from land onto the sea) costs 1 extra move, and a turn begun at sea refills 1 move fewer, so Infantry sail 4 hexes a turn, Tanks 3 and guns 2. A ground unit with only 1 move a turn couldn't board at all, and its attack marches would stay on land too; with the current speeds every unit has at least 3, so all of them can sail. Flying units ignore all of this. A unit stranded at sea with 1 move (say, one that gained Range from a modifier) still gets 1 move a turn to reach land (`SEA_PENALTY`, `MapWar.turn_allowance`/`can_sail`). They can't stop on a flag. Ground units may pass their own cards but not another nation's; flying units pass over anything. Standing on enemy land doesn't take it: hexes still change hands only when a nation collapses. When that happens, the loser keeps its units that are away from home (on enemy land or at sea) and loses only the cards on the hexes it cedes, unless it is wiped out. Sailing matters because of attack ranges: on the world map the Atlantic is about 16 hexes wide, so armies must cross the sea to reach a nation overseas. Buildings, Walls and flags never move, and a card deployed this turn moves from next turn. Hover a unit to see its moves. Each AI nation moves its units after deploying and before firing. Each unit picks the hex it can reach that scores best for being:
    - within its attack range of an enemy card or flag (otherwise, as close to the nearest one as it can get)
    - behind one of its own Walls (the wall between it and the nearest enemy)
    - beside its Barracks or Interceptors
    - not flanked there (a hex between enemy units scores worse, the more so the more of them)
    - close to badly wounded enemy cards

  The rules are in `MapWar.move_allowance` / `reachable` / `move` / `ai_move`.
- **Marching to the front:** a nation's whole attack is resolved first, so each unit's real targets are known: random picks, and new targets chosen after an earlier shot killed the old one. The screen then replays it. All units march out together, hex by hex, toward their actual target; a unit firing several shots (Rocket Launcher) heads for the one most central to all of its targets. HP bars and flags stay at their pre-attack values until each shot lands, and cards that are about to die stay on the map until the shot that kills them. When a shot brings a nation down mid-attack, the replay splits into waves. Units firing after the collapse only set off once the flag has visibly re-formed, and they march to its new spot. Ground units walk over their own land, cross open sea in a small boat in their nation's colour, and cross the border into the land of the nation they attack, but never through a third nation's land. Flying units fly straight. Melee units stop on the free hex closest to their target, right beside it when they can reach. Ranged units stop no closer than 3 hexes (`RANGED_GAP`). A walk only ends on a hex no card or flag stands on and no other walker is heading to, so units never overlap; a unit with no better free hex stays put. Each unit fires from where it stopped, then they all walk back. A march takes at most about 1 second each way at 1x; longer routes step faster. It is visual only: the cards never leave their hexes (`walk_out`/`walk_back`/`at_sea` in `scripts/world_map_view.gd`, `_walk_path`, `WALK_STEP`, `WALK_MAX` and `RANGED_GAP` in `scripts/world_map.gd`).
- **Campaigns (story mode):** **Campaign** on the main menu opens eight story campaigns, one per faction, that tell a single history between them. Each campaign covers a different part of it, and the **Chronicle** button lists every chapter of every campaign in order. Every chapter's war covers exactly the land its winner ends up with, so each victory is the version of events the other campaigns build on. For example, the Insurgents' first chapter is fought over exactly the land they hold when the State Troops' first chapter begins.

  | Act | Chapters, in order |
  |---|---|
  | I. Before the Storm | Corporate 1 (Mexico, vs Peace Keepers) · Horde 1 (East China, vs Peace Keepers) · Corporate 2 (Alaska, vs Horde) · Coalition 1 (Poland, vs Horde) · Corporate 3 (the Gulf Coast, vs their own Mercenaries) |
  | II. The Proxy Wars | Horde 2 (Central Asia, vs Insurgents) · Fundamentalists 1 (Iraq, vs Insurgents) · Fundamentalists 2 (the Levant, vs Peace Keepers) · Peace Keepers 1 (Indochina, vs Insurgents) · Fundamentalists 3 (Egypt, vs Mercenaries) · Mercenaries 1 (Libya, vs Peace Keepers) · Mercenaries 2 (the Maghreb, vs Coalition) · Coalition 2 (Italy, vs Mercenaries) · Coalition 3 (Britain, vs Corporate) · Insurgents 1 (Anatolia, vs State Troops) |
  | III. A State of Emergency | State 1 · State 2 · Mercenaries 3 (the Fezzan, vs Fundamentalist remnants) · Peace Keepers 2 (Sudan, vs Fundamentalist remnants) · State 3 · Horde 3 (Chukotka, vs Corporate) · State 4 |
  | IV. The World Against Us | Insurgents 2 (Britain, vs Coalition loyalists) · Insurgents 3 (northern France, vs State Troops) · Peace Keepers 3 (the Sahel, vs Mercenaries) · State 5 |

  Each campaign has an illustrated intro and outro for every chapter, a finale, and a defeat screen in its own colours. Chapters unlock one by one within a campaign, and progress is kept per campaign in `user://story.json`. The seven newer campaigns are in `scripts/story_campaigns.gd` (with `ACTS`), and their maps are `story_<campaign>_<n>.json`. Their pictures come from data in `COMPOSED` in `tools/story_art.py`. Two extra map frames cover them: the Central Asian steppe and the Sahel/Sudan.

  The State Troops campaign, *A State of Emergency*, has five chapters. Each chapter opens with an illustrated intro (typed-out text; a click, Space or Enter shows it all) and an objective. Winning plays an outro over the next chapter's illustration and unlocks the next chapter. Losing shows the fallen flag and offers a retry. Progress is kept in `user://story.json`, separate from the save slot.

  | Chapter | Map | The war |
  |---|---|---|
  | 1. Smoke Over Anatolia | Byzantium (Balkans and Anatolia only) | The Insurgents hold the south-eastern two thirds of Anatolia |
  | 2. Fire From the South | Byzantium | The State Troops hold the Balkans and Anatolia; the Fundamentalists hold the Levant, northern Arabia and Egypt (east of Libya) |
  | 3. The Puppet Masters | Europe & Mediterranean | Everything won so far, plus the Transcaucasus (Georgia, Armenia, Azerbaijan), so the State Troops meet the Horde (Russia) on land along the Caucasus ridge; the Horde's Mercenaries hold Libya |
  | 4. Appetite | Europe & Mediterranean | The State Troops add Libya and the Russian Caucasus and turn on the Coalition (the EU) |
  | 5. The World Against Us | World | Every conquest so far, against the Horde (Russia and East China), the Corporate Troops (North America), Insurgents in Britain and northern France, and Peace Keepers everywhere else |

  Every chapter of every campaign starts with its own forces on top of each nation's default starting cards, for both the player and the enemy. They are free, and random placements differ each play. After the tutorial, each chapter is built around an asymmetry between the two sides:
    - **Extra cards at the start**, placed by rule: near a city, along a border (or the middle of it), on mountains, in a lat/lon box, or beside an earlier placement. For example, State chapter 1 has 8 Insurgent Infantry dug in on mountains; State chapter 4 has Coalition Corporations at London, Berlin and Paris, each guarded by an Interceptor and a Fighter Jet.
    - **Reinforcements** that land at the start of their nation's turn in a given round (`turn` in a rule). Examples: a second Fundamentalist wave at Cairo on turn 3, Corporate jets on turn 4 and tanks on turn 6. Cards with no free hex to land on wait and try again the next turn, and reinforcements still on their way are kept in saves. The battle log announces each landing.
    - **Nation tweaks** (`setup`): a different max HP, starting Influence, Money or Bio. For example, brittle 80 HP zealots, an unpaid Mercenary army with 0 Money, or a State Troops empire with 250 HP in the final chapter. Values are absolute, and factions already start differently (State Troops 180 HP, Horde 200, Corporate Troops 70, and so on).
    - **A Forces briefing** on the map at the start of the chapter. It explains the matchup (what each side is good at, and how to exploit it) and lists every reinforcement on the way, with its turn, so nothing that lands later is a surprise.

  Themes include holding a line until the armour arrives, a Great Wall to fly over rather than shoot at, mountain guerrillas against siege guns, air power against flak that arrives on turn 3, an enemy economy that grows every turn you wait, and a cross-Channel war fought only by guns and wings.

  These are the `FORCES` table (`extras`, `setup`, `forces`) in `tools/make_story.py`, with State chapter 1's extras inline in `CHAPTERS`. They are applied by `MapWar.apply_setup`, `MapWar.place_extras` and `MapWar.arrive_reinforcements`.

  Chapter 1 doubles as the tutorial, with two briefings on the map that wait for a click:
    - **At the start:** the camera glides to the dug-in Insurgent Infantry. The briefing explains mountain cover (1 less damage per hit) and how targeting works, and suggests putting a Wall between the armies (it adapts to whether you hold a Wall).
    - **After the first End Turn:** a second briefing explains combat (marching and firing, HP and BioCost, flag hits, collapses and Influence) and wishes you luck.

  The text is the `briefing`/`combat_briefing` entries in `scripts/story_text.gd`, so any chapter can have them.

  An epilogue follows the last chapter. Everything outside a chapter's war is greyed out: it is never owned, entered or fought over. The Europe & Mediterranean map is the Europe map's scale, extended south to 24N and east to 52E so Libya, Egypt and the Caucasus fit (the Europe map itself stops at 34N). The chapter maps are `Assets/Maps/story_<n>.json`, made by `python3 tools/make_story.py`, which defines territories as lat/lon regions so conquests line up between maps. The illustrations are `Assets/Story/*.png`, from `python3 tools/story_art.py` (preview: `build/previews/story.png`). The words are in `scripts/story_text.gd`, and the screens in `scripts/story.gd` / `scenes/Story.tscn`. Story maps don't appear in New Game's map chooser.
- **Follow camera:** after you end your turn, the camera flies to each other nation in turn, framing its whole territory while it shops and deploys. Its attack then plays out one defender at a time, and so does yours. Before each fight, the camera glides to centre on the action, meaning where the shots land, and zooms in as close as it can while keeping the attackers in view, with about 1.5 hexes of margin. While following, it may look past the map's edges, so fights by a pole or a regional map's border still sit in the middle; your own pans and zooms keep the usual limits. On the world map it takes the short way round across the date line. When your turn comes back, the camera returns to where you left it. The **Follow** toggle in the map's top-right bar turns it off (`frame_for`/`glide_to` in `scripts/world_map_view.gd`, `CAM_GLIDE` in `scripts/world_map.gd`). Next to it, **Skip others' fights** settles battles between two other nations at once: no marches, shots or camera flights, and the battle log gets one line per fight (for example "Horde hits Coalition Army: 42 damage, 1 card destroyed"). Their turns also stop waiting for deploy and move animations. Fights you attack in or are attacked in still play out in full. An AI round takes about a second instead of five or more. The setting is remembered in `user://settings.cfg`. Both toggles show their state: a green light and a gold edge when on, a dark light when off.
- **Round report:** at the start of each of your turns after the first, a report shows what every nation did to every other last round (your attack plus every AI turn). It covers:
    - damage **dealt**, how much of it went into **flags**, and **kills** (with the HP each kill cost its owner)
    - damage **added** by Barracks, home ground (+1 per shot fired from the attacker's own land), flanking (the target hemmed in by enemy units), modifiers (negative for Defensive Doctrine), unit bonuses (Special Ops x2 against ground, Anti Aircraft x3 against flying) and Fighter Jet splash
    - damage **blocked** by Interceptors, mountains, forests and flying units dodging melee

  It opens on **Your fights** (your attacks, then attacks on you) with an **All nations** tab, and a summary line of damage dealt, taken and stopped. The **Round report** button next to the battle log reopens it; Esc or Close shuts it. The numbers come from `MapWar.round_stats`, and hovering a column header explains it. Click a column header to sort the whole table by it, and click again to flip the order. Number columns start biggest-first, From/To start A-Z, and a gold arrow marks the sorted column. The sort is kept while you play. Below the table, **Your economy this turn** shows where your Money and Bio came from: base income, each kind of building that pays (for example "Factory x2 +30"), modifiers, anything lost to the 200 cap, and your **upkeep** (always listed, even at 0), ending with the before and after totals. Next to them, the **Influence** you earned last round, split into hexes taken and enemy buildings destroyed (`MapWar.last_economy`, `income_breakdown`, `influence_log`).
- **Minimap:** the map's bottom-left corner shows the whole map with every nation's territory, flags, card positions, and a gold frame around what the main view shows. Click or drag on it to move the camera (`scripts/minimap.gd`).
- **Nation art:** every nation fields its own version of every card, drawn from the shared pixel art with its own colours, headgear, camo and emblem:
    - State Troops: olive drab, gold star, steel helmets
    - Insurgents: desert sand with rust patches, orange sun, chequered shemaghs
    - Fundamentalists: slate-green splinter camo, purple flame, dark headwraps
    - Mercenaries: black tiger stripes, skull, red berets and shades
    - Peace Keepers: white with UN-blue helmets and wreath
    - Horde: riveted rust-maroon iron, claw marks, fur hats
    - Coalition Army: blue-grey digital camo, green cross, goggles
    - Corporate Troops: glossy violet, teal neon coin and visors

  Buildings change brick, glass and roof colours and fly the nation's colour on the barracks flag. The map, hover cards, your hand and the shop all use the owner's art. Frames live in `Assets/Cards/<card>/nations/<nation>/` (256px idle frames); regenerate them with `python3 tools/retro_overhaul.py nations`, which also writes a contact sheet to `build/previews/nations.png`. The legacy card-battle screens keep the shared art.
- **Rendering:** the terrain is a single GPU mesh built once per map: the ocean has one mesh per wave phase, and the land mesh is rebuilt only when borders or the selection change. Panning and zooming just move and scale it. Grid lines and borders are precomputed line lists, and the minimap redraws only when the camera or the cards change (its view frame is a separate layer). Everything else is drawn in layers (`scripts/world_map_view.gd`), each redrawn only when what it shows changes:
  - grid, borders and flags; marks under the units (zones, rings, buff glows); the units; marching units; marks over the units (shields, flank arrows, shots, hover); stat chips; damage numbers.
  - **Panning and zooming don't redraw.** Each layer is drawn with `SCROLL_SLACK` pixels of extra content round the screen and slid (and, while the camera zooms, scaled) by the camera's change since it was drawn. A layer is redrawn once it has moved too far, scaled more than `ZOOM_SLACK`, or a frame after the camera stops.
  - The units redraw 4 times a second (the sprite frames) or when the war changes. The animated marks redraw 20 times a second, but there are only a few of them. Marching units have their own layer, so the rest of the army stays put while they walk.
  - Per-card state (owner, sprite, Barracks buff, Interceptor cover, flanking, damage) lives in a cache (`unit_cache()`). A move or a kill patches just the cards around it, and a new turn, money, modifiers or borders rebuild it.
  - Unit sprites, owner bases, aura/shield/ripple effects and stat-chip art come from shared textures (unit frames in one atlas), drawn kind by kind, so a few hundred units batch into a handful of draw calls.
  - The AI's thinking is spread over frames: `MapWar.ai_move_sliced` / `ai_build_sliced` and the attack resolution in `_nation_attacks` give the map a frame every `AI_THINK_USEC`, with the same results as the unsliced versions (`tests/unit/test_fast_paths.gd`). Nearest-enemy searches use breadth-first distance fields (`MapCampaign.distance_field`) instead of scanning every card for every hex.
  - Your deck's card art loads on a background thread when the map opens.
  - To measure frame times, run `godot --path . --resolution 1600x900 -s tools/dev/profile.gd` (optionally `PROF_MAP=<id>`). For a crowded map, run `tools/dev/stress_profile.gd`: it fills every nation's land with cards and measures idle and panning at several zooms, a whole AI round (`STRESS_COMBAT=1`), and per-layer redraw costs (`STRESS_LAYERS=1`). Its header lists every option.
- **Stat chips:** under every card on the map, small rounded see-through chips show its HP (a heart) and, for units, the damage each shot deals from where it stands (a sword; Barracks, home ground and modifiers included; "3x4" for Rocket Launchers and Howitzers). During an attack replay the HP ticks down with each hit. The chips hide when you zoom far out (`_draw_stat_chips`, `STAT_CHIP_MIN_HEX` in `scripts/world_map_view.gd`).
- **Hover help:** hover a card in your hand, a shop card or any card on the map to see its description card (art, HP/damage or income, costs, special effect) with [Flying]/[Grounded] and [HasRange]/[Melee] trait boxes. Hovering any hex shows its terrain with what it does right after the name, for example "Jungle (units take 2 less damage per hit from flying attackers)", "Ocean (ground units here are in boats: ...)" or "· Ruins (...)". Map cards also show their owner, Barracks, home-ground, mountain and forest bonuses, and their **next shot**, with a dashed arrow to the target. Flags, gauges, Influence and the Shop button have tooltips too.
- Controls: click a card in the hand bar, then a glowing hex (Esc cancels). Space or End Turn ends your turn. Speed toggles 1x/2x/4x for the AI turns. Hover any hex for its owner, card, HP and damage.
- Camera: the map opens zoomed in on your capital. Scroll wheel or trackpad pinch zooms (1x-4x), dragging with the right (or middle) mouse button or a two-finger trackpad swipe pans (it wraps east-west like a globe; a left drag draws a selection box instead), arrows/WASD pan, +/- zoom, and H or the Home button returns to your capital.
- Rules live in `Classes/GameBoard/MapWar.gd` (covered by `tests/unit/test_map_war.gd`). Saves include every card on the map, nation HP/Bio/Money and the turn.

## Card battles on the 4x10 grid (legacy)
The original card-battle run and its tutorial are no longer on the main menu. The code (`scenes/Game.tscn`, `GodotHelpers/GameController.gd`) stays in the project, so older saves of that mode still resume, and the world war reuses its cards, decks, modifiers and shop rules.

## Project Structure
```
project.godot          - input map for keyboard+gamepad+touch, gl_compatibility renderer (widest support)
icon.svg               - app icon
scenes/Main.tscn       - main scene: Node2D + CanvasLayer UI + touch D-pad
scripts/main.gd        - grid, turn logic, enemy AI, drawing (no external assets - draws with draw_rect/draw_circle)
scripts/dungeon_generator.gd - random rooms + L-corridors, cross-platform RNG
export_presets.cfg     - one-click exports for Windows/macOS/Linux/Web
```

## Cross-Platform Builds
In Godot: Project -> Export
- **Windows**: `build/roguelike.exe` (x86_64)
- **macOS**: `build/roguelike.zip` (universal)
- **Linux**: `build/roguelike.x86_64`
- **Web**: `build/web/index.html` (run with `godot --headless --export-release Web` or via editor; host on itch.io / GitHub Pages)

Renderer is `gl_compatibility` so it runs on low-end mobile and web without Vulkan.
Stretch mode is `canvas_items`, so text and UI are drawn at the window's real resolution (sharp on Retina and scaled windows). Both fonts are switched to MSDF rendering at startup (`GameState._ready`, since `.import` files are gitignored), so they stay crisp at any size.

## Art (8-bit pixel art)
All sprites are generated by `tools/retro_overhaul.py` (stdlib-only Python). It covers cards (20-frame idle + attack), projectiles, effects, piles, modifiers, faction flags and backdrops, UI icons, gauges and board tiles. To regenerate everything, or only some groups:
```
python3 tools/retro_overhaul.py               # everything
python3 tools/retro_overhaul.py cards kit     # groups: cards projectiles effects piles modifiers players ui kit nations
```
The generator's `kit` group also writes the pixel UI kit (9-slice buttons, panels) and `Assets/UI/retro_theme.tres`, which is the project-wide theme. That theme uses Atkinson Hyperlegible, a typeface designed by the Braille Institute for legibility, for UI text and its bold weight for titles (`Assets/Fonts`, SIL OFL, license included). The earlier pixel fonts, Pixelify Sans and Press Start 2P, are still in `Assets/Fonts` but unused. Controls choose a style with `theme_type_variation`: `PrimaryButton`, `DangerButton`, `SelectedButton`, `GoldPanel` or `TitleLabel`.

World-map terrain tiles are pixel art drawn at runtime by `scripts/tile_art.gd`. `tools/bw_overhaul.py` is the previous art generator; running it would overwrite the current art.

Screenshot helper for checking UI changes without clicking through the game:
```
godot --path . -s tools/dev/screenshot.gd -- res://scenes/Game.tscn /tmp/shot.png 160 battle_select
```

AI tuning: the map AI's choices (what it buys, what it builds and where, how it moves) are named settings in `MapWar.AI_DEFAULT`, and `MapWar.ai_policy[nation]` can override any of them. `tools/dev/ai_tournament.gd` plays two strategies against each other in headless games. Each pair is two games on the same map and seed, with a random half of the nations on strategy A, then the sides swapped, so faction strength cancels out. It reports A's average gain in share of the land, with its standard error:
```
T_A='{"w_cohesion": 2.0}' T_B='{}' T_PAIRS=8 T_MAP=europe T_ROUNDS=25 godot --headless --path . -s tools/dev/ai_tournament.gd
```
The current AI came out of five rounds of such self-play against the first AI (`MapWar.AI_CLASSIC`). On fresh seeds it gains about +1.5 points of Europe and +2.7 points of the world map per nation (t about 5), roughly 12-21% more land. What works:
  - keeping units together, and only moving when a spot is clearly better (`w_cohesion`, `w_stay`); this is most of the gain
  - fearing flanks less, since staying together already prevents them
  - closing in faster when out of range
  - placing new units nearest the actual threat
  - buying the modifier that suits the deck and the cards with the most firepower and HP per Influence

AI-only games also fire Missiles and Nukes (`ai_use_items`). What did not help, or hurt: keeping Money back for Interceptors, valuing home ground more, chasing wounded enemies harder, ganging up on the weakest neighbour, thinning Walls from the deck, skipping Walls, building units before economy, and pulling toward enemy flags. The main menu's **Difficulty** setting picks the AI for New Game and Campaign alike. **Hard** (the default) is the tuned AI, and **Normal** is the classic one, a gentler opponent, especially in the story chapters. The choice is saved in `user://settings.cfg` and applied to every AI nation when a war starts or a save loads (`GameState.apply_ai_difficulty`), and the battle log names it at the start of a game.

## Sound & music
The music is a modern synthesized score, made by `tools/soundtrack.py` (stdlib-only Python). It uses detuned analog-style pads through resonant filters, plucked arpeggios with ping-pong delay, sub bass, a felt piano, electronic drums with sidechain pumping, and a stereo reverb with a soft-clipping master. It writes three seamless looping stereo tracks (32 kHz) to `Assets/Audio/music/`:

| File | Title | Style | Where it plays |
|---|---|---|---|
| `menu.wav` | Long Shadows | slow cinematic theme, D minor, 84 bpm | main menu, story screens |
| `map.wav` | Command Table | strategy electronica that builds and thins out, A minor, 100 bpm | the war map |
| `battle.wav` | Front Line | driving hybrid with a breakdown, E minor, 128 bpm | card battles |

The sound effects are still 8-bit, from `tools/chiptune.py` (emulating 2 pulse channels, a triangle and a noise channel), in `Assets/Audio/sfx/`:
```
python3 tools/soundtrack.py         # the music (or: menu / map / battle)
python3 tools/chiptune.py           # the sound effects (chipmusic: the old 8-bit tunes)
```
`GodotHelpers/SoundManager.gd` (autoload) plays them. It crossfades music between scenes, gives every text button a click and hover sound, and each weapon has its own firing sound. **M** or the **Sound: On/Off** button mutes, and the setting is saved in `user://audio.cfg`.

## Tweaking
- `scripts/main.gd` top constants: `GRID_WIDTH`, `GRID_HEIGHT`, `TILE_SIZE`, `NUM_ROOMS`, `NUM_ENEMIES`
- `scripts/dungeon_generator.gd`: `generate(num_rooms, min_size, max_size)`

## Next Steps
- Add items/inventory, fog-of-war, stairs, save system
- Replace `draw_rect` tiles with TileMap + spritesheet
- Add Android/iOS export presets (requires export templates)
