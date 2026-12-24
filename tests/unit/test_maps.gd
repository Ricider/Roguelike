extends GutTest
# GUT suite for the selectable campaign maps (world + regional) and terrain rules.

func after_each():
	WorldMap.use_map("world") # static map state: always hand the world map back

func test_every_map_loads_with_eight_capitals_on_land():
	for id in WorldMap.MAPS:
		assert_true(WorldMap.use_map(id), "%s loads" % id)
		assert_eq(WorldMap.ROWS.size(), WorldMap.GRID_H, "%s rows" % id)
		for r in WorldMap.ROWS:
			assert_eq((r as String).length(), WorldMap.GRID_W, "%s row width" % id)
		var seen := {}
		assert_eq(WorldMap.nations().size(), 8, "%s has all 8 factions" % id)
		for n in WorldMap.nations():
			var d := n as Dictionary
			var x := int(d["x"])
			var y := int(d["y"])
			assert_true(WorldMap.is_land(x, y), "%s: %s capital on land" % [id, d["capital"]])
			assert_false(seen.has(Vector2i(x, y)), "%s: %s capital has its own hex" % [id, d["capital"]])
			seen[Vector2i(x, y)] = true

func test_every_map_starts_a_playable_campaign():
	for id in WorldMap.MAPS:
		WorldMap.use_map(id)
		var c := MapCampaign.new("State Troops")
		assert_eq(c.alive_nations().size(), 8, "%s: all nations start with land" % id)
		for n in WorldMap.nations():
			var nm := str((n as Dictionary)["name"])
			assert_true(_enemy_near(c, nm), "%s: %s has someone to fight, by land or a short sail" % [id, nm])
			for sd in WorldMap.nation_seeds(nm):
				assert_eq(c.owner_of(sd.x, sd.y), nm, "%s: %s holds its own cities" % [id, nm])
			assert_true(c.tiles_of(nm).all(func(t): return WorldMap.is_land(t.x, t.y)), "%s: %s starts on land only" % [id, nm])

# Is another nation's land within 8 hexes of `nation`'s (next door, or a short sail away)?
func _enemy_near(c: MapCampaign, nation: String) -> bool:
	var others: Array = []
	for k in c.owner.keys():
		if str(c.owner[k]) != nation:
			others.append(MapWar.key_to_hex(str(k)))
	var dist: PackedInt32Array = MapCampaign.distance_field(others)[0]
	for t in c.tiles_of(nation):
		if dist[t.y * WorldMap.GRID_W + t.x] <= 8:
			return true
	return false

func test_regional_maps_do_not_wrap():
	WorldMap.use_map("europe")
	assert_false(WorldMap.WRAPS, "Europe has edges")
	var edge := Vector2i(0, 10)
	for nb in MapCampaign.wrapped_neighbors(edge):
		assert_true((nb as Vector2i).x <= 1, "no neighbour on the far side")
	assert_eq(MapCampaign.hex_distance(Vector2i(0, 10), Vector2i(WorldMap.GRID_W - 1, 10)), WorldMap.GRID_W - 1, "straight distance, no wrap")
	WorldMap.use_map("world")
	assert_true(WorldMap.WRAPS, "the world wraps")

func test_regional_capitals_at_real_cities():
	WorldMap.use_map("east_asia")
	var tokyo := WorldMap.nation_start("Corporate Troops")
	assert_true(MapCampaign.hex_distance(tokyo, WorldMap.hex_for_latlon(35.68, 139.69)) <= 1, "Tokyo where Tokyo is")
	WorldMap.use_map("europe")
	var paris := WorldMap.nation_start("Coalition Army")
	assert_true(MapCampaign.hex_distance(paris, WorldMap.hex_for_latlon(48.86, 2.35)) <= 1, "Paris where Paris is")
	var sea := WorldMap.hex_for_latlon(55.0, 3.0) # North Sea
	assert_false(WorldMap.is_land(sea.x, sea.y), "North Sea is water")

func test_picking_on_a_regional_map():
	WorldMap.use_map("byzantium")
	var view := WorldMapView.new()
	add_child_autofree(view)
	view.size = Vector2(1400, 800)
	view.center_on(Vector2i(10, 10), 2.0)
	view.pan_by(Vector2(5000, 5000)) # clamps at the map edge instead of wrapping
	var m: Array = view.metrics()
	var hits := 0
	for y in range(WorldMap.GRID_H):
		for x in range(WorldMap.GRID_W):
			var p: Vector2 = view.screen_pos(Vector2i(x, y), m)
			if p.x > 0 and p.x < view.size.x and p.y > 0 and p.y < view.size.y:
				assert_eq(view.tile_at_point(p), Vector2i(x, y), "hex %d,%d picks itself" % [x, y])
				hits += 1
	assert_true(hits > 50, "a good chunk of the map is on screen")
	assert_eq(view.tile_at_point(Vector2(-500, -500)), Vector2i(-1, -1), "off-map picks nothing")

func test_campaign_save_remembers_its_map():
	WorldMap.use_map("east_asia")
	var c := MapCampaign.new("Corporate Troops")
	var d := c.to_data()
	WorldMap.use_map("world")
	var c2 := MapCampaign.from_data(d)
	assert_eq(WorldMap.MAP_ID, "east_asia", "loading switches back to the saved map")
	assert_false(c2.has_meta("restarted"), "same grid: not restarted")
	assert_eq(c2.owner, c.owner, "territory restored")

# --- mountain cover -----------------------------------------------------------
func _mountain_and_plain() -> Array:
	var mountain := Vector2i(-1, -1)
	var plain := Vector2i(-1, -1)
	for y in range(2, WorldMap.GRID_H - 2):
		for x in range(2, WorldMap.GRID_W - 2):
			var t := WorldMap.terrain_at(x, y)
			if t == WorldMap.MOUNTAIN and mountain.x < 0:
				mountain = Vector2i(x, y)
			elif t == WorldMap.GRASSLAND and plain.x < 0:
				plain = Vector2i(x, y)
	return [mountain, plain]

func _hit(target_card: Card, at: Vector2i, shooter: Card = null) -> int:
	var c := MapCampaign.new("Horde")
	var w := MapWar.new()
	w.setup(c, func(_nm): return Player.new(100, 200, 200), Player.new(100, 200, 200))
	for k in w.units.keys().duplicate():
		w._remove(k)
	w._put("Coalition Army", target_card, at)
	var shooter_hex := MapCampaign.wrapped_neighbors(at)[0] as Vector2i
	w._put("Horde", shooter if shooter != null else Tank.new(), shooter_hex)
	var log := w.fire(MapCampaign.key_of(shooter_hex.x, shooter_hex.y))
	return int(log[0]["damage"])

func test_ground_units_on_mountains_take_two_less_damage_from_ground_units():
	var spots := _mountain_and_plain()
	assert_true(spots[0].x >= 0 and spots[1].x >= 0, "found a mountain and a plain hex")
	var tank_dmg := Tank.new().Damage
	assert_eq(_hit(Infantry.new(), spots[1]), tank_dmg, "full damage on grassland")
	assert_eq(_hit(Infantry.new(), spots[0]), tank_dmg - 2, "2 less on a mountain")
	# flying units get no cover (a non-ranged Tank still halves vs Flying)
	assert_eq(_hit(Drone.new(), spots[0]), tank_dmg / 2, "drones get no mountain cover")
	assert_eq(MapWar.terrain_adjusted(Infantry.new(), spots[0], 1, Tank.new()), 1, "never below 1")
	assert_eq(MapWar.terrain_adjusted(Wall.new(), spots[0], 5, Tank.new()), 5, "buildings/walls get no cover")

func _terrain_hex(kind: String) -> Vector2i:
	for y in range(2, WorldMap.GRID_H - 2):
		for x in range(2, WorldMap.GRID_W - 2):
			if WorldMap.terrain_at(x, y) == kind:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func test_units_in_forests_take_less_damage_from_flying_attackers():
	var forest := _terrain_hex(WorldMap.JUNGLE)
	var plain := _terrain_hex(WorldMap.GRASSLAND)
	assert_true(forest.x >= 0 and plain.x >= 0, "found a forest and a plain hex")
	var drone_dmg := Drone.new().Damage
	assert_eq(_hit(Infantry.new(), plain, Drone.new()), drone_dmg, "a drone hits full on grassland")
	assert_eq(_hit(Infantry.new(), forest, Drone.new()), maxi(1, drone_dmg - MapWar.FOREST_COVER), "2 less in a forest")
	assert_eq(MapWar.FOREST_COVER, 2)
	assert_eq(MapWar.terrain_adjusted(Infantry.new(), forest, 6, Drone.new()), 4, "6 from a flying attacker: 4 in a forest")
	assert_eq(_hit(Infantry.new(), forest), Tank.new().Damage, "no forest cover against ground attackers")
	assert_eq(MapWar.terrain_adjusted(Infantry.new(), forest, 1, Drone.new()), 1, "never below 1")
	assert_eq(MapWar.terrain_adjusted(Wall.new(), forest, 5, Drone.new()), 5, "buildings get no forest cover")

func test_buildings_cannot_be_placed_on_mountains():
	var c := MapCampaign.new("Horde")
	var w := MapWar.new()
	w.setup(c, func(_nm): return Player.new(100, 200, 200), Player.new(100, 200, 200))
	for k in w.units.keys().duplicate():
		w._remove(k)
	# a mountain hex some nation owns (not its flag hex)
	var nation := ""
	var peak := Vector2i(-1, -1)
	for y in range(WorldMap.GRID_H):
		for x in range(WorldMap.GRID_W):
			var o := c.owner_of(x, y)
			if peak.x < 0 and o != "" and WorldMap.terrain_at(x, y) == WorldMap.MOUNTAIN and c.capital_site(o) != Vector2i(x, y):
				peak = Vector2i(x, y)
				nation = o
	assert_true(peak.x >= 0, "found an owned mountain hex")
	var p: Player = w.players[nation]
	p.MoneySupply = 200
	p.BioSupply = 200
	for b in [Barracks.new(), Wall.new(), Housing.new(), Factory.new(), Interceptor.new()]:
		p.Hand = [b]
		assert_eq(w.can_place(nation, b, peak), "Buildings can't be placed on mountains", "%s is refused" % (b as Card).card_name)
	var inf := Infantry.new()
	p.Hand = [inf]
	w._put(nation, Housing.new(), MapCampaign.wrapped_neighbors(peak)[0]) # in its deploy zone
	assert_eq(w.can_place(nation, inf, peak), "", "units may stand on mountains")
	# the AI never picks a mountain for a building either
	for i in range(20):
		var t := w.best_hex_for(nation, Barracks.new())
		assert_ne(WorldMap.terrain_at(t.x, t.y), WorldMap.MOUNTAIN, "AI keeps buildings off mountains")

# --- the Americas, World 2x and the newer regional maps -----------------------------
# Land hexes reachable by land from `from` without entering `blocked` (hex -> true).
func _walk(from: Vector2i, blocked: Dictionary = {}) -> Dictionary:
	var seen := {from: true}
	var queue: Array = [from]
	while not queue.is_empty():
		for nb in MapCampaign.wrapped_neighbors(queue.pop_back()):
			var t: Vector2i = nb
			if WorldMap.is_land(t.x, t.y) and not seen.has(t) and not blocked.has(t):
				seen[t] = true
				queue.append(t)
	return seen

func test_the_americas_meet_at_panama_only():
	for id in ["world", "world_2x"]:
		WorldMap.use_map(id)
		var north := WorldMap.nation_start("Corporate Troops")
		var south := WorldMap.nation_start("Peace Keepers")
		var isthmus := {}
		for y in range(WorldMap.GRID_H):
			for x in range(WorldMap.GRID_W):
				var ll := WorldMap.hex_latlon(x, y)
				if ll.x > 4.0 and ll.x < 14.0 and ll.y > -90.0 and ll.y < -76.0:
					isthmus[Vector2i(x, y)] = true
		assert_true(_walk(north).has(south), "%s: San Francisco to Rio by land" % id)
		assert_false(_walk(north, isthmus).has(south), "%s: only through Central America, not the Caribbean" % id)
		var cuba := _walk(WorldMap.hex_for_latlon(21.4, -79.0))
		assert_lt(cuba.size(), 10, "%s: Cuba is an island" % id)

func test_world_2x_has_twice_the_hexes():
	WorldMap.use_map("world")
	var hexes := WorldMap.GRID_W * WorldMap.GRID_H
	WorldMap.use_map("world_2x")
	assert_almost_eq(float(WorldMap.GRID_W * WorldMap.GRID_H) / hexes, 2.0, 0.05)
	assert_true(WorldMap.WRAPS)

func test_new_maps_cover_their_regions():
	# [map, [[place, lat, lon, land?], ...]]
	for spec in [
		["greece", [["Sparta", 37.07, 22.43, true], ["Lesbos", 39.2, 26.3, true], ["Izmir", 38.4, 27.3, true], ["the Aegean", 38.6, 25.3, false]]],
		["scandinavia", [["Gotland", 57.5, 18.5, true], ["Tallinn", 59.3, 24.8, true], ["Vilnius", 54.7, 25.3, true], ["Warsaw's north", 53.2, 21.0, true],
			["Rostock", 54.0, 12.2, true], ["Aland", 60.2, 20.0, true], ["the Baltic", 56.0, 19.0, false], ["the Gulf of Bothnia", 62.0, 19.5, false]]],
		["mediterranean", [["Sicily", 37.5, 14.2, true], ["Crete", 35.25, 24.9, true], ["Beirut", 33.8, 35.9, true], ["Gibraltar's hinterland", 36.7, -5.5, true], ["the open sea", 34.5, 18.5, false]]],
		["southeast_asia", [["Alice Springs", -23.7, 133.9, true], ["Tasmania", -42.0, 146.6, true], ["Borneo", 1.0, 114.0, true], ["the Coral Sea", -17.0, 152.0, false]]],
		["middle_east", [["Edirne", 41.8, 26.8, true], ["Mashhad", 36.3, 59.6, true], ["Aswan", 24.1, 32.9, true], ["Aden", 13.3, 45.0, true],
			["the Caspian Sea", 39.5, 51.2, false], ["the Persian Gulf", 27.2, 51.2, false]]],
	]:
		WorldMap.use_map(spec[0])
		for p in spec[1]:
			var t := WorldMap.hex_for_latlon(p[1], p[2])
			assert_eq(WorldMap.is_land(t.x, t.y), p[3], "%s: %s is %s" % [spec[0], p[0], "land" if p[3] else "sea"])

func test_named_islands_belong_to_someone():
	WorldMap.use_map("greece")
	var c := MapCampaign.new("State Troops")
	for isle in [["Corfu", 39.6, 19.85], ["Lesbos", 39.2, 26.3], ["Naxos", 37.05, 25.5], ["Santorini", 36.4, 25.43]]:
		var t := WorldMap.hex_for_latlon(isle[1], isle[2])
		assert_ne(c.owner_of(t.x, t.y), "", "%s has an owner" % isle[0])

func test_islands_are_not_joined_to_the_mainland():
	# [map, [[place, lat, lon, other shore, lat, lon], ...]]
	for spec in [
		["greece", [["Crete", 35.25, 24.9, "Sparta", 37.07, 22.43], ["Rhodes", 36.2, 28.0, "Izmir", 38.4, 27.3], ["Lesbos", 39.2, 26.3, "Izmir", 38.4, 27.3],
			["Euboea", 38.6, 23.95, "Athens", 37.98, 23.73], ["Thrace", 41.2, 26.0, "Izmir", 38.4, 27.3]]],
		["europe", [["London", 51.51, -0.13, "Paris", 48.86, 2.35], ["Dublin", 53.35, -6.5, "London", 51.51, -0.13], ["Madrid", 40.42, -3.7, "Algeria", 35.0, 2.0]]],
		["scandinavia", [["Copenhagen", 55.68, 12.3, "Malmo", 55.9, 13.9], ["Copenhagen", 55.68, 12.3, "Jutland", 56.0, 9.3], ["Saaremaa", 58.4, 22.5, "Riga", 56.95, 24.4]]],
		["mediterranean", [["Sicily", 37.5, 14.2, "Rome", 41.9, 12.7], ["Spain", 38.0, -4.0, "Morocco", 34.0, -4.0], ["Thrace", 41.5, 26.5, "Anatolia", 39.5, 32.0]]],
		["east_asia", [["Tokyo", 35.68, 139.5, "Seoul", 37.57, 127.0], ["Taiwan", 23.7, 121.0, "Manila", 14.9, 120.98]]],
		["southeast_asia", [["Java", -7.2, 110.0, "Sumatra", -2.5, 103.5], ["Sumatra", 0.0, 101.5, "Malaya", 4.0, 102.0], ["New Guinea", -5.5, 142.0, "Australia", -20.0, 143.0], ["Manila", 14.9, 120.98, "Borneo", 1.0, 114.0]]],
		["world", [["Japan", 36.0, 138.0, "Beijing", 39.9, 114.0], ["Alaska", 65.0, -155.0, "Siberia", 65.0, 170.0], ["Australia", -25.0, 134.0, "New Guinea", -5.0, 141.0]]],
	]:
		WorldMap.use_map(spec[0])
		for p in spec[1]:
			var a := WorldMap.hex_for_latlon(p[1], p[2])
			var b := WorldMap.hex_for_latlon(p[4], p[5])
			assert_true(WorldMap.is_land(a.x, a.y), "%s: %s is land" % [spec[0], p[0]])
			assert_true(WorldMap.is_land(b.x, b.y), "%s: %s is land" % [spec[0], p[3]])
			assert_false(_walk(a).has(b), "%s: no walking from %s to %s" % [spec[0], p[0], p[3]])

func test_real_land_links_stay():
	for spec in [["mediterranean", [30.0, 31.0, 31.8, 35.2]], ["middle_east", [30.0, 31.2, 31.8, 35.2]], ["world", [28.0, 30.0, 33.0, 44.0]], ["greece", [37.4, 22.3, 39.6, 22.4]]]:
		WorldMap.use_map(spec[0])
		var a := WorldMap.hex_for_latlon(spec[1][0], spec[1][1])
		var b := WorldMap.hex_for_latlon(spec[1][2], spec[1][3])
		assert_true(_walk(a).has(b), "%s: Suez (or Corinth) can be walked" % spec[0])

func test_old_saves_fit_a_corrected_coastline():
	WorldMap.use_map("world")
	var c := MapCampaign.new("Corporate Troops")
	var d := c.to_data()
	var panama := Vector2i(21, 19) # sea in them
	var sea := Vector2i(23, 18) # land in saves from before the fix
	assert_true(WorldMap.is_land(panama.x, panama.y))
	assert_false(WorldMap.is_land(sea.x, sea.y))
	(d["owner"] as Dictionary).erase(MapCampaign.key_of(panama.x, panama.y))
	d["owner"][MapCampaign.key_of(sea.x, sea.y)] = "Corporate Troops"
	var c2 := MapCampaign.from_data(d)
	assert_false(c2.has_meta("restarted"), "the campaign carries on")
	assert_eq(c2.owner_of(sea.x, sea.y), "", "nobody owns the sea")
	assert_ne(c2.owner_of(panama.x, panama.y), "", "the new land is claimed")
