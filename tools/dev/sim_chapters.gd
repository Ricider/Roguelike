extends SceneTree
# Plays story chapters headlessly with the AI on the player's side too (the same
# shop / deploy / move / fire logic the AI nations use), several times each, and
# reports how they end: a check that every chapter can be won.
#
#   godot --headless --path . -s tools/dev/sim_chapters.gd                 # every chapter
#   SIM_MAPS=story_2,story_horde_1 SIM_RUNS=5 SIM_TURNS=80 godot --headless --path . -s tools/dev/sim_chapters.gd
#   SIM_TRACE=1 also prints each round of the first run (land, HP, units, Money, Bio, damage).
#   SIM_SEED=n shifts the random seeds, for a different set of games.
#
# Mission objectives count (StoryMission). The stand-in for the player is the ordinary AI
# plus a little purpose: convoys walk towards their goal, and half the army heads for the
# nearest marked target. A person who reads the briefing should do a good deal better.
#
# Per run: WIN (turn), LOSS (turn), or STALL (turn limit) with each nation's share of
# the land; "quiet" counts the rounds in which nobody damaged anybody (a stalemate sign).

const DEFAULT_RUNS := 3
const DEFAULT_TURNS := 60

func _init() -> void:
	var runs := int(OS.get_environment("SIM_RUNS")) if OS.get_environment("SIM_RUNS") != "" else DEFAULT_RUNS
	var turns := int(OS.get_environment("SIM_TURNS")) if OS.get_environment("SIM_TURNS") != "" else DEFAULT_TURNS
	var seed_base := int(OS.get_environment("SIM_SEED")) # shift the seeds to get different games
	var ids: Array = []
	if OS.get_environment("SIM_MAPS") != "":
		ids = Array(OS.get_environment("SIM_MAPS").split(","))
	else:
		for cid in StoryText.ORDER:
			for n in range(1, StoryText.count(cid) + 1):
				ids.append(StoryText.map_id(cid, n))
	var gs = load("res://GodotHelpers/GameState.gd").new()
	var bad: Array = []
	for mid in ids:
		var line: Array = []
		var wins := 0
		for r in range(runs):
			var res := _play(gs, str(mid), turns, 1000 + seed_base + r)
			line.append(res["text"])
			if res["won"]:
				wins += 1
		print("%-26s %d/%d won | %s" % [mid, wins, runs, " | ".join(line)])
		if wins == 0:
			bad.append(mid)
	print("NOT WON IN ANY RUN: ", bad if not bad.is_empty() else "none")
	gs.free()
	quit()

func _bonus(w: MapWar) -> String:
	if w.mission == null:
		return ""
	var b: Array = w.mission.bonus_score()
	return " +%d/%d" % b

# What the ordinary AI doesn't know: where this mission wants its units.
func _steer(w: MapWar, n: String) -> void:
	var m := w.mission
	var convoy := {}
	for o in m.objectives():
		if str(o["type"]) == "reach" and not m.is_done(o):
			for h in m.tagged(str(o["tag"])):
				var k := MapCampaign.key_of((h as Vector2i).x, (h as Vector2i).y)
				convoy[k] = true
				_walk(w, n, k, StoryMission._hex(o["city"]["hex"]))
	m.update()
	var goals: Array = []
	for mk in m.marks():
		if str(mk[1]) in ["target", "goal"]:
			goals.append(mk[0])
	if goals.is_empty() or not convoy.is_empty():
		return
	var i := 0
	for k in w.cards_of(n):
		if not (w.units[k]["card"] is Unit):
			continue
		i += 1
		if i % 2 == 0:
			var from := MapWar.key_to_hex(k)
			if w._closest_targets(n, from, w.flag_sites(), 4).is_empty():
				w.move_group(n, [k], MapWar._nearest_of(goals, [from]))

# One unit's turn along the shortest open road to `goal` (over land where it can).
func _walk(w: MapWar, n: String, k: String, goal: Vector2i) -> void:
	var dist := {goal: 0}
	var queue: Array = [goal]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for nb in MapCampaign.wrapped_neighbors(cur):
			var t := nb as Vector2i
			if dist.has(t) or WorldMap.is_void(t.x, t.y) or w.is_deadlands(t) or not WorldMap.is_land(t.x, t.y):
				continue
			dist[t] = int(dist[cur]) + 1
			queue.append(t)
	var best := MapWar.key_to_hex(k)
	var best_d := float(dist.get(best, 999))
	for t in w.reachable(k).keys():
		var d := float(dist.get(t, 999)) + (0.0 if w._nearest_enemy_unit(n, t) > 4 else 1.5)
		if d < best_d:
			best_d = d
			best = t
	if best != MapWar.key_to_hex(k):
		w.move(n, k, best)

func _play(gs, mid: String, max_turns: int, seed: int) -> Dictionary:
	WorldMap.use_map(mid)
	var faction := str(StoryText.campaign(WorldMap.STORY_CAMPAIGN).get("faction", "State Troops"))
	var c := MapCampaign.new(faction)
	var w := MapWar.new()
	seed(seed)
	w.setup(c, func(nm): return gs.make_player_by_name(nm), gs.make_player_by_name(faction, true))
	w.rng.seed = seed
	var quiet := 0
	while w.turn <= max_turns:
		var dealt := 0
		w.reset_round_stats()
		for n in w.turn_order():
			if not w.alive(n):
				continue
			w.begin_turn(n)
			if c.has_won():
				return {"won": true, "text": "WIN t%d%s" % [w.turn, _bonus(w)]}
			if c.has_lost():
				return {"won": false, "text": "LOSS t%d (%s)" % [w.turn, w.mission.fail_text if w.mission != null else "no land"]}
			w.ai_shop(n)
			w.ai_use_items(n)
			w.ai_build(n)
			if n == faction and w.mission != null:
				_steer(w, n)
			w.ai_move(n)
			for k in w.attackers_of(n):
				if w.units.has(k):
					for e in w.fire(k):
						dealt += int(e.get("damage", 0))
			w.resolve_collapses()
			w.end_turn(n)
			if c.has_won():
				return {"won": true, "text": "WIN t%d%s" % [w.turn, _bonus(w)]}
			if c.has_lost():
				return {"won": false, "text": "LOSS t%d (%s)" % [w.turn, w.mission.fail_text if w.mission != null else "no land"]}
		if dealt == 0:
			quiet += 1
		if OS.get_environment("SIM_TRACE") == "1" and seed == 1000 + int(OS.get_environment("SIM_SEED")):
			var row: Array = []
			for nm in w.players.keys():
				if w.alive(nm):
					var p: Player = w.players[nm]
					var live_units := 0
					for cc in p.DrawPile + p.DiscardPile + p.Hand:
						if cc is Unit:
							live_units += 1
					var out_dmg := 0
					var kills := 0
					for key in w.round_stats.keys():
						if str(key).begins_with(str(nm) + "|"):
							out_dmg += int(w.round_stats[key].get("dealt", 0))
							kills += int(w.round_stats[key].get("kills", 0))
					row.append("%s %dhex hp%d/%d u%d $%d bio%d dealt%d kills%d" % [str(nm).substr(0, 4), c.tiles_of(nm).size(), p.HitPoints, p.MaxHitPoints, w.unit_count(nm), p.MoneySupply, p.BioSupply, out_dmg, kills])
			print("  t%d dealt %d | %s" % [w.turn, dealt, " | ".join(row)])
		w.turn += 1
	var total := 0
	var shares: Array = []
	for nm in c.alive_nations():
		total += c.tiles_of(str(nm)).size()
	for nm in c.alive_nations():
		shares.append("%s %d%%" % [str(nm).substr(0, 4), roundi(100.0 * c.tiles_of(str(nm)).size() / maxf(total, 1))])
	return {"won": false, "text": "STALL [%s] quiet %d" % [", ".join(shares), quiet]}
