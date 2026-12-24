extends GutTest
# GUT suite for the story campaigns: eighty mission maps and what they start with,
# their words and pictures, the missions' rules (StoryMission) and the progress file.

const DIR := "user://story.json"

func after_each():
	WorldMap.use_map("world")

func _each(cb: Callable) -> void:
	for cid in StoryText.ORDER:
		for n in range(1, StoryText.count(cid) + 1):
			cb.call(cid, n, StoryText.map_id(cid, n))

func _counts(w: MapWar) -> Dictionary:
	var out := {}
	for k in w.units.keys():
		var key := "%s|%s" % [w.units[k]["owner"], (w.units[k]["card"] as Card).card_name]
		out[key] = int(out.get(key, 0)) + 1
	return out

func _cards(w: MapWar, nation: String, card_name: String) -> Array:
	var out: Array = []
	for k in w.units.keys():
		if str(w.units[k]["owner"]) == nation and (w.units[k]["card"] as Card).card_name == card_name:
			out.append(k)
	return out

func _touches(w: MapWar, k: String, pred: Callable) -> bool:
	for nb in MapCampaign.wrapped_neighbors(MapWar.key_to_hex(k)):
		if pred.call(nb as Vector2i):
			return true
	return false

func _faction_war(map_id: String, with_extras: bool = true) -> MapWar:
	WorldMap.use_map(map_id)
	var faction := str(StoryText.campaign(WorldMap.STORY_CAMPAIGN).get("faction", "State Troops"))
	var saved: Array = WorldMap.EXTRAS
	if not with_extras:
		WorldMap.EXTRAS = []
	var gs = load("res://GodotHelpers/GameState.gd").new()
	var w := MapWar.new()
	w.setup(MapCampaign.new(faction), func(nm): return gs.make_player_by_name(nm), gs.make_player_by_name(faction, true))
	WorldMap.EXTRAS = saved
	gs.free()
	return w

func test_the_chronicle_holds_every_chapter_once():
	var seen := {}
	for act in StoryText.acts():
		for pair in act["chapters"]:
			var key := "%s_%d" % [pair[0], pair[1]]
			assert_false(seen.has(key), "%s appears once" % key)
			seen[key] = true
	var total := 0
	for cid in StoryText.ORDER:
		total += StoryText.count(cid)
		for n in range(1, StoryText.count(cid) + 1):
			assert_true(seen.has("%s_%d" % [cid, n]), "%s %d is in the chronicle" % [cid, n])
	assert_eq(seen.size(), total, "and nothing else")
	# each campaign's chapters come in its own order
	var pos := {}
	var i := 0
	for act in StoryText.acts():
		for pair in act["chapters"]:
			pos["%s_%d" % [pair[0], pair[1]]] = i
			i += 1
	for cid in StoryText.ORDER:
		for n in range(2, StoryText.count(cid) + 1):
			assert_lt(int(pos["%s_%d" % [cid, n - 1]]), int(pos["%s_%d" % [cid, n]]), "%s chapter %d comes after %d" % [cid, n, n - 1])

func test_set_piece_jets_get_an_airport():
	for cid in StoryText.ORDER:
		for n in range(1, StoryText.count(cid) + 1):
			var map_id := StoryText.map_id(cid, n)
			WorldMap.use_map(map_id)
			var faction := str(StoryText.campaign(WorldMap.STORY_CAMPAIGN).get("faction", "State Troops"))
			var gs = load("res://GodotHelpers/GameState.gd").new()
			var w := MapWar.new()
			w.setup(MapCampaign.new(faction), func(nm): return gs.make_player_by_name(nm), gs.make_player_by_name(faction, true))
			gs.free()
			for k in w.units.keys():
				if w.units[k]["card"] is FighterJet:
					var owner := str(w.units[k]["owner"])
					assert_true(w.in_airport_range(owner, MapWar.key_to_hex(k)), "%s: %s's Fighter Jet starts in range of an Airport" % [map_id, owner])

func test_every_campaign_chapter_is_playable():
	for cid in StoryText.ORDER:
		var faction := str(StoryText.campaign(cid)["faction"])
		assert_true(StoryText.count(cid) >= 10, "%s has at least ten missions" % cid)
		for n in range(1, StoryText.count(cid) + 1):
			var map_id := StoryText.map_id(cid, n)
			assert_true(WorldMap.use_map(map_id), "%s loads" % map_id)
			assert_eq(WorldMap.STORY_CAMPAIGN, cid, "%s knows its campaign" % map_id)
			assert_eq(WorldMap.STORY_CHAPTER, n, "%s knows its chapter" % map_id)
			var c := MapCampaign.new(faction)
			assert_true(c.is_alive(faction), "%s: the player's %s start with land" % [map_id, faction])
			assert_true(c.alive_nations().size() >= 2, "%s: there is somebody to fight" % map_id)
			for nm in c.alive_nations():
				var cap := c.capital_site(str(nm))
				assert_eq(c.owner_of(cap.x, cap.y), str(nm), "%s: %s's flag on its own land" % [map_id, nm])
			for k in c.owner.keys():
				var t := MapWar.key_to_hex(str(k))
				assert_false(WorldMap.is_void(t.x, t.y), "%s: nothing owned out of play" % map_id)
			assert_false(c.has_won(), "%s is not won at the start" % map_id)

func test_every_starting_extra_lands():
	for cid in StoryText.ORDER:
		for n in range(1, StoryText.count(cid) + 1):
			var map_id := StoryText.map_id(cid, n)
			var a := _counts(_faction_war(map_id, true))
			var b := _counts(_faction_war(map_id, false))
			var want := {}
			for r in WorldMap.EXTRAS:
				if int(r.get("turn", 1)) <= 1:
					var key := "%s|%s" % [r["nation"], r["card"]]
					want[key] = int(want.get(key, 0)) + int(r["count"])
			for key in want.keys():
				assert_eq(int(a.get(key, 0)) - int(b.get(key, 0)), int(want[key]), "%s: all of %s land" % [map_id, key])

# --- words and pictures ---------------------------------------------------------
func test_every_campaign_has_its_words_and_pictures():
	for cid in StoryText.ORDER:
		var camp: Dictionary = StoryText.campaign(cid)
		for key in ["faction", "title", "subtitle", "era"]:
			assert_ne(str(camp.get(key, "")), "", "%s has a %s" % [cid, key])
		var ep: Dictionary = StoryText.epilogue(cid)
		assert_false((ep.get("lines", []) as Array).is_empty(), "%s has a finale" % cid)
		assert_not_null(StoryText.image(str(ep["image"])), "%s finale picture" % cid)
		assert_not_null(StoryText.image(str(StoryText.defeat(cid)["image"])), "%s defeat picture" % cid)
	var pictures := {}
	_each(func(cid, n, id):
		var ch: Dictionary = StoryText.chapter(cid, n)
		assert_gt((ch["intro"] as Array).size(), 1, "%s has a briefing" % id)
		assert_false((ch["goals"] as Array).is_empty(), "%s says what to do" % id)
		assert_not_null(StoryText.image(str(ch["image"])), "%s has its picture" % id)
		assert_false(pictures.has(ch["image"]), "%s has a picture of its own" % id)
		pictures[ch["image"]] = true
		if id != "story_10": # the last word on it is the epilogue
			assert_false((ch["outro"] as Array).is_empty(), "%s has an outro" % id))

func test_everybody_who_speaks_has_a_name_and_a_face():
	var talked := {}
	var hear := func(lines: Array) -> void:
		for l in lines:
			if l is Array:
				talked[str(l[0])] = true
	for cid in StoryText.ORDER:
		hear.call(StoryText.epilogue(cid)["lines"])
	_each(func(cid, n, id):
		var ch: Dictionary = StoryText.chapter(cid, n)
		hear.call(ch["intro"])
		hear.call(ch["outro"])
		WorldMap.use_map(id)
		for e in WorldMap.MISSION["events"]:
			hear.call(e["radio"]))
	assert_gt(talked.size(), 20, "a proper cast")
	for who in talked.keys():
		assert_ne(str(StoryText.cast(who).get("name", "")), "", "%s has a name" % who)
		assert_not_null(StoryText.portrait(who), "%s has a portrait" % who)

func test_a_lost_mission_says_why():
	assert_eq(StoryText.defeat("horde", "Europe woke up.")["lines"][0], "Europe woke up.")
	assert_eq(str(StoryText.defeat("state")["title"]), StoryText.DEFEAT_TITLE)

# --- the maps --------------------------------------------------------------------
func test_campaign_handoffs_line_up():
	# the Insurgents' week in Anatolia is fought over exactly what the State Troops' story starts without
	WorldMap.use_map("story_1")
	var held: Array = MapCampaign.new("State Troops").tiles_of("Insurgents")
	WorldMap.use_map("story_insurgents_6")
	var ins := MapCampaign.new("Insurgents")
	var fought: Array = ins.tiles_of("Insurgents") + ins.tiles_of("State Troops")
	fought.sort()
	held.sort()
	assert_eq(fought, held)

func test_greyed_out_areas():
	WorldMap.use_map("story_1")
	var rome := WorldMap.hex_for_latlon(41.9, 12.5)
	var ankara := WorldMap.hex_for_latlon(39.93, 32.85)
	assert_true(WorldMap.is_void(rome.x, rome.y), "Italy is out of the first mission")
	assert_false(WorldMap.is_void(ankara.x, ankara.y), "Anatolia is in it")

func test_every_mission_can_be_done_and_is_not_done_yet():
	_each(func(_cid, _n, id):
		var w := _faction_war(id)
		var m := w.mission
		assert_not_null(m, "%s is a mission" % id)
		assert_false(m.objectives().is_empty(), "%s has objectives" % id)
		m.update()
		assert_eq(m.result, 0, "%s is undecided at the start" % id)
		for o in m.objectives():
			assert_false(m.is_done(o), "%s: %s is still to do" % [id, o["text"]])
			for city in o.get("cities", []):
				var h := StoryMission._hex(city["hex"])
				assert_ne(w.campaign.owner_of(h.x, h.y), w.campaign.player_nation, "%s: %s is somebody else's" % [id, city["name"]])
			if str(o["type"]) in ["destroy", "reach"]:
				assert_gt(m.tagged(str(o["tag"])).size(), 0, "%s: %s are on the map" % [id, o["tag"]])
			if str(o["type"]) == "reach":
				assert_eq(m.tagged(str(o["tag"])).size(), int(o["n"]), "%s: exactly those who must get there" % id)
				for h in m.tagged(str(o["tag"])):
					assert_gt(MapCampaign.hex_distance(h, StoryMission._hex(o["city"]["hex"])), 6, "%s: it is a journey" % id)
		for f in m.fails():
			for city in f.get("cities", []):
				var h := StoryMission._hex(city["hex"])
				assert_eq(w.campaign.owner_of(h.x, h.y), w.campaign.player_nation, "%s: %s is yours to lose" % [id, city["name"]])
		if id != "story_1": # the tutorial briefs the player itself
			assert_gt((WorldMap.FORCES.get("lines", []) as Array).size(), 1, "%s explains its forces" % id))

func test_the_arsenal_opens_a_step_at_a_time():
	var w := _faction_war("story_corporate_1")
	var names := func(war: MapWar, nation: String) -> Array:
		var p: Player = war.players[nation]
		return (p.DrawPile + p.Hand + p.DiscardPile).map(func(c): return (c as Card).card_name)
	for banned in ["Nuke", "Missile", "Bomber Jet", "Rocket Launcher"]:
		assert_does_not_have(names.call(w, "Corporate Troops"), banned, "not in the first mission")
		assert_false((w.deck_weights["Corporate Troops"] as Dictionary).has(banned), "nor in its shop")
	assert_has(names.call(_faction_war("story_corporate_10"), "Corporate Troops"), "Nuke", "everything by the last")
	var air := _faction_war("story_coalition_8")
	assert_does_not_have(names.call(air, "Coalition Army"), "Tank", "aircraft only")

# --- the rules -------------------------------------------------------------------
func _mission_war(def: Dictionary) -> MapWar:
	WorldMap.use_map("story_2")
	WorldMap.MISSION = def
	var gs = load("res://GodotHelpers/GameState.gd").new()
	var w := MapWar.new()
	w.setup(MapCampaign.new("State Troops"), func(nm): return gs.make_player_by_name(nm), gs.make_player_by_name("State Troops", true))
	gs.free()
	WorldMap.MAP_ID = "" # so that the next use_map reads the real mission again
	return w

func test_survive_and_turn_limits():
	var w := _mission_war({"objectives": [{"id": "s", "type": "survive", "n": 3, "text": ""}]})
	w.turn = 3
	w.mission.update()
	assert_false(w.campaign.has_won(), "round 3 has to be over")
	w.turn = 4
	w.mission.update()
	assert_true(w.campaign.has_won())
	w = _mission_war({"objectives": [{"id": "b", "type": "bank", "n": 9999, "text": ""}], "fail": [{"type": "turns", "n": 2, "rule": "", "text": "Too late."}]})
	w.turn = 2
	w.mission.update()
	assert_false(w.campaign.has_lost(), "the last round counts")
	w.turn = 3
	w.mission.update()
	assert_true(w.campaign.has_lost())
	assert_eq(w.mission.fail_text, "Too late.")

func test_destroy_protect_and_break():
	var w := _mission_war({"objectives": [{"id": "d", "type": "destroy", "tag": "depot", "text": ""}, {"id": "k", "type": "break", "nation": "Insurgents", "n": 2, "text": ""}],
		"bonus": [{"id": "q", "type": "destroy", "tag": "depot", "by": 5, "text": "", "reward": {"influence": 30}}]})
	var inf0: int = (w.players["State Troops"] as Player).Influence
	for h in w.mission.tagged("depot"):
		w._remove(MapCampaign.key_of(h.x, h.y))
	w.mission.update()
	assert_true(w.mission.done.has("d"))
	assert_eq((w.players["State Troops"] as Player).Influence, inf0 + 30, "the bonus pays")
	assert_eq(w.mission.bonus_score(), [1, 1])
	assert_false(w.campaign.has_won(), "one of two objectives")
	for i in range(2):
		(w.players["Insurgents"] as Player).HitPoints = 0
		w.ledger["Insurgents"] = {"State Troops": 50}
		w.resolve_collapses()
	assert_true(w.campaign.has_won(), "both collapses counted")
	w = _mission_war({"objectives": [{"id": "s", "type": "survive", "n": 9, "text": ""}], "fail": [{"type": "protect", "tag": "depot", "rule": "", "text": "Gone."}]})
	w.mission.update()
	var first: Vector2i = w.mission.tagged("depot")[0]
	w._remove(MapCampaign.key_of(first.x, first.y))
	w.mission.update()
	assert_true(w.campaign.has_lost(), "one lost is one too many")

func test_convoys_walk_slowly_and_leave_when_they_arrive():
	var w := _faction_war("story_5")
	var m := w.mission
	m.update()
	var ks: Array = m.tagged("ledger").map(func(h): return MapCampaign.key_of(h.x, h.y))
	assert_eq(ks.size(), 2)
	assert_eq(w.turn_allowance(ks[0]), 2, "loaded down")
	assert_eq(w.card_hp(w.units[ks[0]]["card"]), 60, "and tougher than most")
	var goal := StoryMission._hex(m.objectives()[0]["city"]["hex"])
	for i in range(2):
		var info: Dictionary = w.units[ks[i]]
		w.units.erase(ks[i])
		w.units[MapCampaign.key_of(goal.x + i, goal.y)] = info
		m.update()
		assert_eq(m.arrived["reach_ledger"], i + 1)
		assert_false(w.campaign.has_lost(), "arriving is not being lost")
	assert_true(w.campaign.has_won())

func test_events_talk_land_and_change_sides():
	var w := _mission_war({"objectives": [{"id": "s", "type": "survive", "n": 9, "text": ""}], "events": [
		{"id": "a", "when": {"turn": 2}, "radio": [["aydar", "Hello"]], "do": [
			{"defect": {"from": "State Troops", "to": "Insurgents", "near": [37.9, 40.2], "radius": 1}},
			{"objective": {"id": "n", "type": "bank", "n": 5000, "text": "Get rich"}},
			{"cards": {"Missile": 1}}]},
		{"id": "b", "when": {"turn": 3}, "radio": [], "do": [{"strike": {"by": "Insurgents", "card": "Nuke", "near": [38.5, 38.0]}}]}]})
	w.mission.update()
	assert_true(w.mission.radio.is_empty(), "not yet")
	var before := w.campaign.tile_count("State Troops")
	w.turn = 2
	w.mission.update()
	w.mission.update()
	assert_eq(w.mission.radio, [["aydar", "Hello"]], "once")
	assert_lt(w.campaign.tile_count("State Troops"), before, "somebody changed sides")
	assert_eq(w.mission.objectives().size(), 2, "a new objective")
	assert_true((w.players["State Troops"] as Player).Hand.any(func(c): return c is Missile))
	w.turn = 3
	w.mission.update()
	assert_true(w.scars.values().has("wasteland"), "and the sun came up")

func test_a_save_keeps_the_mission():
	var w := _faction_war("story_5")
	w.mission.update()
	w.mission.my_collapses = 2
	w.mission.broken = {"Mercenaries": 1}
	w.mission.fired = {"e0": true}
	var d: Dictionary = JSON.parse_string(JSON.stringify(w.to_data()))
	var gs = load("res://GodotHelpers/GameState.gd").new()
	var w2 := MapWar.from_data(d, w.campaign, func(nm): return gs.make_player_by_name(nm), gs.make_player_by_name("State Troops", true))
	gs.free()
	assert_eq(w2.mission.tagged("ledger").size(), 2, "the carriers are still the carriers")
	var h: Vector2i = w2.mission.tagged("ledger")[0]
	assert_eq(w2.turn_allowance(MapCampaign.key_of(h.x, h.y)), 2, "still slow")
	assert_eq(w2.mission.my_collapses, 2)
	assert_eq(int(w2.mission.broken["Mercenaries"]), 1)
	assert_true(w2.mission.fired.has("e0"))

func test_reinforcements_land_on_their_turn():
	var w := _faction_war("story_3")
	var due: Array = w.upcoming_reinforcements()
	assert_eq(due.map(func(r): return int(r["turn"])), [3, 4, 6], "three on the way")
	w.turn = 2
	w.begin_turn("Fundamentalists")
	assert_true(w.last_arrivals.is_empty())
	w.turn = 3
	w.begin_turn("Fundamentalists")
	assert_eq(w.last_arrivals.size(), 4, "the second wave")
	var w2 := w.to_data()
	assert_eq((w2["pending"] as Array).size(), 2, "a save keeps the rest")

# --- the screens -----------------------------------------------------------------
func test_briefings_are_told_in_beats():
	var beats: Array = load("res://scripts/story.gd").beats_of(["One.", "Two.", ["aydar", "Sir."], "Three."])
	assert_eq(beats, [{"who": "", "text": "One.\n\nTwo."}, {"who": "aydar", "text": "Sir."}, {"who": "", "text": "Three."}])

func test_the_tracker_lists_everything():
	var w := _faction_war("story_3")
	w.mission.update()
	var rows: Array = MissionHud.rows_for(w.mission)
	assert_eq(rows.map(func(r): return r[0]), ["todo", "guard", "guard", "bonus"])
	assert_eq(rows[0][2], "round 1 of 8")

func test_progress_from_before_the_longer_campaigns_goes_on():
	var had := FileAccess.file_exists(DIR)
	var old := FileAccess.get_file_as_string(DIR) if had else ""
	var gs = load("res://GodotHelpers/GameState.gd").new()
	var write := func(text: String) -> void:
		var f := FileAccess.open(DIR, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	write.call(JSON.stringify({"campaigns": {"horde": {"unlocked": 3, "completed": [1, 2, 3]}}}))
	assert_eq(int(gs.story_progress("horde")["unlocked"]), 4, "the next mission is open")
	gs.story_complete("horde", 4, [1, 1])
	assert_eq(int(gs.story_progress("horde")["unlocked"]), 5)
	assert_eq(int(gs.story_progress("horde")["bonus"][4][0]), 1, "with its bonus")
	gs.story_complete("horde", 4, [0, 1])
	assert_eq(int(gs.story_progress("horde")["bonus"][4][0]), 1, "a worse replay does not take it back")
	gs.free()
	if had:
		write.call(old)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
