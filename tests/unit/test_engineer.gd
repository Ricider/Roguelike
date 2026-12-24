extends GutTest
# Engineers (MapWar.engineer_repair / engineer_steal). Synthetic territory on row 10
# as in test_map_war.gd: A owns 10-14, B 15-25, C 26-30; flags at 12, 20 and 28.

const A := "Horde"
const B := "Coalition Army"

var _gs: Node = null

func before_all():
	_gs = load("res://GodotHelpers/GameState.gd").new()

func after_all():
	_gs.free()

# Real decks, so what each nation has "available" is what it has in the game.
func _war() -> MapWar:
	var c := MapCampaign.new(A)
	var w := MapWar.new()
	w.setup(c, func(nm): return _gs.make_player_by_name(nm), _gs.make_player_by_name(A, true))
	for k in w.units.keys().duplicate():
		w._remove(k)
	var owner := {}
	for x in range(10, 15):
		owner[MapCampaign.key_of(x, 10)] = A
	for x in range(15, 26):
		owner[MapCampaign.key_of(x, 10)] = B
	for x in range(26, 31):
		owner[MapCampaign.key_of(x, 10)] = "Insurgents"
	c.owner = owner
	w.rng.seed = 99
	return w

func _names(loot: Dictionary) -> Array:
	var out: Array = loot.keys().map(func(k): return k[1])
	out.sort()
	return out

func test_stats():
	var e := Engineer.new()
	assert_eq([e.HitPoints, e.Damage, e.MoneyCost, e.BioCost, e.InfluenceCost], [10, 1, 10, 20, 30])
	assert_gt(e.BioCost, e.MoneyCost)
	assert_false(e.Flying or e.HasRange)
	assert_eq(MapWar.deploy_anchors(e), ["Housing", "Barracks"])

func test_repairs_own_adjacent_buildings_once():
	var w := _war()
	w._put(A, Engineer.new(), Vector2i(12, 11))
	w._put(A, Engineer.new(), Vector2i(12, 9)) # both touch 12,10 or its neighbours
	var next_to := MapCampaign.wrapped_neighbors(Vector2i(12, 11))
	var shared := Vector2i(-1, -1)
	for h in next_to:
		if MapCampaign.wrapped_neighbors(Vector2i(12, 9)).has(h):
			shared = h
	var wall := Wall.new()
	w._put(A, wall, shared)
	wall.HitPoints -= 5
	var far := Wall.new()
	w._put(A, far, Vector2i(15, 11))
	far.HitPoints -= 5
	var tank := Tank.new()
	w._put(A, tank, Vector2i(13, 11))
	tank.HitPoints -= 5
	w.engineer_repair(A)
	assert_eq(wall.HitPoints, 18, "+3, once, with two Engineers beside it")
	assert_eq(far.HitPoints, 15, "not next to it: nothing")
	assert_eq(tank.HitPoints, 20, "units aren't repaired")
	w.engineer_repair(A)
	assert_eq(wall.HitPoints, 20, "never above its maximum")

func test_what_each_building_gives():
	var w := _war()
	var made := func(site: String) -> Array:
		var out: Array = w.cards_made_at(B, site).keys()
		out.sort()
		return out
	assert_eq(made.call("Barracks"), ["Barracks", "Engineer", "Infantry", "Missile", "Special Ops"], "what it makes, and itself")
	assert_eq(made.call("Housing"), ["Engineer", "Housing", "Infantry", "Special Ops"])
	assert_eq(made.call("Factory"), ["Artilery", "Drone", "Factory", "Rocket Launcher", "Tank"])
	assert_eq(made.call("Corporation"), ["Corporation", "Drone"])
	assert_eq(made.call("Airport"), ["Airport", "Bomber Jet", "Drone", "Fighter Jet", "Missile"])
	for site in ["Wall", "Hospital", "Interceptor"]:
		assert_eq(made.call(site), [site], "just the building")
	assert_eq(made.call("flag"), ["Artilery", "Drone", "Engineer", "Infantry", "Missile", "Nuke", "Rocket Launcher", "Special Ops", "Tank"])
	assert_false(w.cards_made_at("Insurgents", "Barracks").has("Missile"), "only what that enemy has: no Missiles for the Insurgents")
	assert_false(w.cards_made_at("Insurgents", "flag").has("Nuke"))

func test_odds_follow_influence_cost():
	var w := _war()
	var bar := w.cards_made_at(B, "Barracks")
	assert_almost_eq(bar["Engineer"] / bar["Missile"], 2.0, 0.001, "30 against 60 Influence: twice as likely")
	var flag := w.cards_made_at(B, "flag")
	# at a flag: 10x the weight, then half (Missile) and 30% (Nuke) of the chance that gives
	var units := 0.0
	var total := 0.0
	for cn in flag.keys():
		total += flag[cn]
		if not cn in ["Missile", "Nuke"]:
			units += flag[cn]
	var full := units + 10.0 / 60.0 + 10.0 / 240.0
	assert_almost_eq(flag["Missile"] / total, 0.5 * (10.0 / 60.0) / full, 0.0001, "a Missile is half as likely as at 10x")
	assert_almost_eq(flag["Nuke"] / total, 0.3 * (10.0 / 240.0) / full, 0.0001, "a Nuke 70% less likely")
	assert_almost_eq(flag["Infantry"], bar["Infantry"], 0.0001, "units don't")
	# the draws match the odds
	w._put(B, Barracks.new(), Vector2i(16, 11))
	var at := MapCampaign.wrapped_neighbors(Vector2i(16, 11))[1] as Vector2i
	w._put(A, Engineer.new(), at)
	var loot := w.engineer_loot(A, at)
	assert_eq(_names(loot), ["Barracks", "Engineer", "Infantry", "Missile", "Special Ops"])
	var seen := {}
	for i in range(4000):
		for got in w.engineer_steal(A):
			seen[got[1]] = int(seen.get(got[1], 0)) + 1
	var sum := 0.0
	var stolen := 0
	for key in loot.keys():
		sum += loot[key]
		stolen += int(seen.get(key[1], 0))
	assert_almost_eq(sum, MapWar.STEAL_CHANCE, 0.0001, "the chances add up to 25%")
	assert_almost_eq(stolen / 4000.0, 0.25, 0.03, "three turns in four bring nothing")
	for key in loot.keys():
		assert_almost_eq(seen.get(key[1], 0) / 4000.0, float(loot[key]), 0.03, "%s drawn as often as its odds say" % key[1])

func test_global_espionage_doubles_the_odds():
	assert_eq(Modifier.by_name("Global Espionage").InfluenceCost, 400)
	var w := _war()
	w._put(B, Factory.new(), Vector2i(16, 11))
	var at := MapCampaign.wrapped_neighbors(Vector2i(16, 11))[1] as Vector2i
	w._put(A, Engineer.new(), at)
	var before := w.engineer_loot(A, at)
	assert_almost_eq(w.steal_chance(A), 0.25, 0.0001)
	(w.players[A] as Player).Modifiers.append(Modifier.by_name("Global Espionage"))
	assert_almost_eq(w.steal_chance(A), 0.5, 0.0001)
	assert_almost_eq(w.steal_chance(B), 0.25, 0.0001, "only its owner's Engineers")
	var after := w.engineer_loot(A, at)
	for key in before.keys():
		assert_almost_eq(float(after[key]), 2.0 * float(before[key]), 0.0001, str(key))

func test_steals_on_top_of_the_draw_pile():
	var w := _war()
	var p: Player = w.players[A]
	w._put(B, Factory.new(), Vector2i(16, 11))
	var at := MapCampaign.wrapped_neighbors(Vector2i(16, 11))[1] as Vector2i
	w._put(A, Engineer.new(), at)
	var before := p.DrawPile.size()
	var enemy_cards: int = (w.players[B] as Player).DrawPile.size()
	var got: Array = []
	while got.is_empty(): # it only works a quarter of the time
		assert_eq(p.DrawPile.size(), before, "nothing until it succeeds")
		got = w.engineer_steal(A)
	assert_eq(got.size(), 1)
	assert_eq(got[0][2], B)
	assert_eq(p.DrawPile.size(), before + 1)
	assert_eq((p.DrawPile[-1] as Card).card_name, got[0][1], "drawn next")
	assert_eq((w.players[B] as Player).DrawPile.size(), enemy_cards, "a copy: the enemy loses nothing")
	assert_eq(w.engineer_steal(B), [], "nothing for the building's own nation")
	w.last_stolen = []
	for i in range(100):
		p.Hand.clear()
		w.begin_turn(A)
		if not w.last_stolen.is_empty():
			break
	assert_eq(w.last_stolen.size(), 1, "begin_turn does it")
	assert_true(p.Hand.any(func(c): return (c as Card).card_name == w.last_stolen[0][1]), "and it is drawn that turn")

func test_flag_gives_missiles_and_nukes():
	var w := _war()
	var flag: Vector2i = w.flag_sites()[B]
	var at := MapCampaign.wrapped_neighbors(flag)[1] as Vector2i
	w._put(A, Engineer.new(), at)
	var names := _names(w.engineer_loot(A, at))
	assert_true(names.has("Nuke") and names.has("Missile"))
	assert_false(names.has("Fighter Jet"), "jets are only made at Airports")

func test_every_nation_and_shop_has_engineers():
	var w := _war()
	for nm in w.players.keys():
		assert_eq(int((w.deck_weights[nm] as Dictionary).get("Engineer", 0)), 2, "%s's shop offers them" % nm)
		var n := 0
		var p: Player = w.players[nm]
		for c in p.DrawPile + p.Hand + p.DiscardPile:
			if c is Engineer:
				n += 1
		assert_eq(n, 2, "%s starts with 2" % nm)
	# a save from before Engineers
	var d := w.to_data()
	for nm in d["weights"].keys():
		(d["weights"][nm] as Dictionary).erase("Engineer")
	var w2 := MapWar.from_data(d, w.campaign, func(nm): return _gs.make_player_by_name(nm), _gs.make_player_by_name(A, true))
	assert_eq(int(w2.deck_weights[B].get("Engineer", 0)), 2, "older saves get them in the shops too")

func test_ai_walks_engineers_to_enemy_buildings():
	var w := _war()
	w._put(B, Factory.new(), Vector2i(18, 10))
	var k := MapCampaign.key_of(14, 10)
	w._put(A, Engineer.new(), Vector2i(14, 10))
	w.refill_moves(A)
	for turn in range(3):
		w.ai_move(A)
		w.refill_moves(A)
	for u in w.cards_of(A):
		if w.units[u]["card"] is Engineer:
			k = u
	assert_false(w.engineer_loot(A, MapWar.key_to_hex(k)).is_empty(), "it ends up beside something to copy")

func test_terrain_only_affects_ground_units():
	var spots := {}
	for y in range(WorldMap.GRID_H):
		for x in range(WorldMap.GRID_W):
			spots[WorldMap.terrain_at(x, y)] = Vector2i(x, y)
	var hill: Vector2i = spots[WorldMap.MOUNTAIN]
	var wood: Vector2i = spots[WorldMap.JUNGLE]
	var inf := Infantry.new()
	var jet := FighterJet.new()
	assert_eq(MapWar.terrain_adjusted(inf, hill, 8, Tank.new()), 6, "mountain: 2 less from ground units")
	assert_eq(MapWar.terrain_adjusted(inf, hill, 8, Drone.new()), 8, "mountain: nothing against flying units")
	assert_eq(MapWar.terrain_adjusted(inf, hill, 8), 8, "nor against Missiles and Nukes")
	assert_eq(MapWar.terrain_adjusted(inf, wood, 8, Drone.new()), 6, "forest: 2 less from flying units")
	assert_eq(MapWar.terrain_adjusted(inf, wood, 8, Tank.new()), 8)
	for attacker in [Tank.new(), Drone.new()]:
		assert_eq(MapWar.terrain_adjusted(jet, hill, 8, attacker), 8, "flying units get no mountain cover")
		assert_eq(MapWar.terrain_adjusted(jet, wood, 8, attacker), 8, "nor forest cover")
	var w := _war()
	w._put(A, jet, Vector2i(12, 11))
	w.scars[MapCampaign.key_of(12, 11)] = "wasteland"
	assert_eq(w.fallout(A), [], "flying units take no fallout")
	assert_eq(jet.HitPoints, FighterJet.new().HitPoints)
