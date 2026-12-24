extends GutTest
# Deadlands (MapWar.is_deadlands) and the map war's own modifiers: Armageddon and
# Lightning Doctrine. Territory on row 10 as in test_items.gd: A 10-14, B 15-25.

const A := "Horde"
const B := "Coalition Army"

func _plain_player(_nm: String) -> Player:
	return Player.new(100, 200, 200)

func _war() -> MapWar:
	var c := MapCampaign.new(A)
	var w := MapWar.new()
	w.setup(c, _plain_player, Player.new(100, 200, 200))
	for k in w.units.keys().duplicate():
		w._remove(k)
	var owner := {}
	for x in range(10, 15):
		owner[MapCampaign.key_of(x, 10)] = A
	for x in range(15, 26):
		owner[MapCampaign.key_of(x, 10)] = B
	c.owner = owner
	w.rng.seed = 1234
	for nm in w.players.keys():
		(w.players[nm] as Player).Hand.clear()
	return w

func _nuke(w: MapWar, t: Vector2i) -> Dictionary:
	var n := Nuke.new()
	var p: Player = w.players[A]
	p.Hand = [n]
	p.MoneySupply = 200
	return w.fire_item(A, n, t)

func _dead(w: MapWar, t: Vector2i) -> void:
	w.scars[MapCampaign.key_of(t.x, t.y)] = "deadlands"

func test_a_second_nuke_makes_deadlands():
	var w := _war()
	w._put(A, BomberJet.new(), Vector2i(12, 10))
	var t := Vector2i(18, 10)
	assert_eq(int(_nuke(w, t)["deadlands"]), 0)
	assert_eq(w.scar_at(t), "wasteland")
	# two hexes on: the 7-hex hearts share only what lies next to both
	var t2 := Vector2i(20, 10)
	var both: Array = w.hexes_within(t, 1).filter(func(h): return MapCampaign.hex_distance(h, t2) <= 1)
	var ev := _nuke(w, t2)
	assert_eq(int(ev["deadlands"]), both.size())
	assert_gt(both.size(), 0)
	for h in w.hexes_within(t, 1) + w.hexes_within(t2, 1):
		assert_eq(w.scar_at(h), "deadlands" if both.has(h) else "wasteland", "%s" % h)
	_nuke(w, t2)
	_nuke(w, t2)
	assert_true(w.is_deadlands(t2), "stays deadlands however often it is hit")
	var w2 := MapWar.from_data(w.to_data(), w.campaign, _plain_player, Player.new(100, 200, 200))
	assert_true(w2.is_deadlands(t2), "survives a save")

func test_nothing_enters_or_crosses_deadlands():
	var w := _war()
	# a wall of deadlands all round (17, 10), two hexes out
	var centre := Vector2i(17, 10)
	for h in w.hexes_within(centre, 2):
		if MapCampaign.hex_distance(h, centre) == 2:
			_dead(w, h)
	for card in [Infantry.new(), Drone.new()]:
		w.units.clear()
		w._put(B, card, centre)
		var reach := w.reachable(MapCampaign.key_of(17, 10))
		assert_gt(reach.size(), 0)
		for t in reach.keys():
			assert_lte(MapCampaign.hex_distance(t, centre), 1, "%s can't leave the ring" % card.card_name)
	# caught on it: free to go
	w.units.clear()
	_dead(w, centre)
	w._put(B, Infantry.new(), centre)
	assert_gt(w.reachable(MapCampaign.key_of(17, 10)).size(), 0, "a unit caught there can leave")
	assert_eq(w.fallout(B).size(), 1, "and takes the fallout meanwhile")

func test_nothing_is_placed_on_deadlands():
	var w := _war()
	var flag := w.campaign.capital_site(B)
	var t := flag + Vector2i(1, 0)
	var p: Player = w.players[B]
	for card in [Wall.new(), Infantry.new()]:
		p.Hand = [card]
		assert_eq(w.can_place(B, card, t), "", "%s: fine before" % card.card_name)
		_dead(w, t)
		assert_string_contains(w.can_place(B, card, t), "Deadlands")
		assert_false(w.deploy_hexes(B, card).has(t))
		w.scars.clear()

func test_doctrines_are_only_sold_in_the_map_war():
	assert_eq(Modifier.by_name("Armageddon Doctrine").InfluenceCost, 500)
	assert_eq(Modifier.by_name("Lightning Doctrine").InfluenceCost, 250)
	var gs = load("res://GodotHelpers/GameState.gd").new()
	for n in WorldMap.nations():
		var p: Player = gs.make_player_by_name(n["name"])
		assert_false(p.has_modifier("Armageddon Doctrine") or p.has_modifier("Lightning Doctrine"), "%s doesn't start with one" % n["name"])
	gs.free()
	var map_seen := {}
	for i in range(200):
		for m in CardFactory.random_modifier_offer_excluding([]):
			assert_false(m.modifier_name in ["Armageddon Doctrine", "Lightning Doctrine", "Global Espionage"], "not in the old card battles")
		for m in CardFactory.random_modifier_offer_excluding([], true):
			map_seen[m.modifier_name] = true
	for name in ["Armageddon Doctrine", "Lightning Doctrine", "Global Espionage"]:
		assert_true(map_seen.has(name), "%s is in the map shops" % name)

func test_armageddon_doctrine_supplies_weapons():
	var w := _war()
	var p: Player = w.players[A]
	assert_eq(w.armageddon_supply(A), [], "nothing without it")
	p.Modifiers.append(Modifier.by_name("Armageddon Doctrine"))
	var got := {"Missile": 0, "Nuke": 0}
	var both := 0
	for i in range(4000):
		var now := w.armageddon_supply(A)
		both += int(now.size() == 2)
		for cn in now:
			got[cn] += 1
	assert_almost_eq(got["Missile"] / 4000.0, 0.5, 0.03)
	assert_almost_eq(got["Nuke"] / 4000.0, 0.25, 0.03)
	assert_almost_eq(both / 4000.0, 0.125, 0.02, "separate rolls")
	p.DrawPile.clear()
	for i in range(100):
		p.Hand.clear()
		w.begin_turn(A)
		if not w.last_doctrine.is_empty():
			break
	assert_true(p.Hand.any(func(c): return (c as Card).card_name == w.last_doctrine[0]), "drawn the same turn")

func test_lightning_doctrine():
	var w := _war()
	var p: Player = w.players[A]
	var tank := Tank.new()
	var wall := Wall.new()
	w._put(A, tank, Vector2i(13, 10))
	w._put(A, wall, Vector2i(14, 10))
	var before := {}
	for card in [Infantry.new(), Tank.new(), Artilery.new(), Drone.new()]:
		before[card.card_name] = w.move_allowance(A, card)
	var mod := Modifier.by_name("Lightning Doctrine")
	w.shops[A] = {"cards": [], "mods": [mod], "remove_used": false}
	p.Influence = 249
	assert_false(w.buy_modifier(A, mod), "costs 250")
	p.Influence = 250
	assert_true(w.buy_modifier(A, mod))
	assert_eq(p.Influence, 0)
	for card in [Infantry.new(), Tank.new(), Artilery.new(), Drone.new()]:
		assert_eq(w.move_allowance(A, card), before[card.card_name] + 2, "%s: 2 hexes further" % card.card_name)
	assert_eq(w.move_allowance(B, Tank.new()), before["Tank"], "only its owner's units")
	assert_eq(tank.HitPoints, 20, "25 HP - 20%, on the map too")
	assert_eq(int(tank.get_meta("map_max_hp")), 20)
	assert_eq(wall.HitPoints, Wall.new().HitPoints, "buildings keep theirs")
	assert_eq(p.effective_hitpoints_for(Infantry.new()), 9, "new units too")
