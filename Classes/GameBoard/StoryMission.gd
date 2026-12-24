# StoryMission: what a story mission asks of the player, beyond "take every hex".
# A mission map (Assets/Maps/story_*.json, written by tools/make_story.py) carries a
# "mission" record (WorldMap.MISSION):
#   "objectives": [{id, type, text, ...}]   all of them must be met to win
#   "fail":       [{type, text, ...}]       any of them loses the mission
#   "bonus":      [{id, type, text, ..., "reward": {influence, money, bio}}]  optional extras
#   "events":     [{id, "when": {...}, "radio": [[speaker, line], ...], "do": [{...}]}]
#   "decks":      {nation: {"only": {card: n}, "ban": [cards], "add": {card: n}, "bare": bool}}
# Objective types:
#   conquer  {nation?}        that nation (or everybody else) holds no land
#   break    {nation, n}      make it collapse n times (you being the one who takes land for it)
#   land     {n}              hold n hexes
#   capture  {cities}         own every one of those cities' hexes
#   destroy  {tag}            none of the cards tagged so are left
#   survive  {n}              get through round n
#   reach    {tag, city, n?}  n cards tagged so (default 1) have come within REACH hexes of the city
#   bank     {n}              have n Influence in hand
# Fail types:
#   turns {n}                 not done by the end of round n
#   protect {tag, all?}       a tagged card is lost (with "all": every one of them)
#   keep {cities}             one of your cities is lost
#   collapses {n}             your own nation collapses n times
# Taking every hex on the map always wins, and losing all of yours always loses.
# Events fire once: {"turn": n} at the start of your turn in round n, {"done": objective id},
# {"collapse": nation, "n": k}, {"lost": tag}. "do" steps: {"extras": rules} (cards land, see
# MapWar.place_extras), {"give": {nation: {influence, money, bio, hp}}}, {"objective": {...}}
# (a new main objective), {"defect": {from, to, near, radius}} (land and cards change sides),
# {"strike": {by, card, near}} (a scripted Missile or Nuke), {"cards": {card: n}} (into your hand).
extends RefCounted
class_name StoryMission

const REACH := 2

var war: MapWar = null
var def: Dictionary = {}
var added: Array = []          # objectives an event added
var done: Dictionary = {}      # objective id -> true
var failed_bonus: Dictionary = {} # bonus id -> true (no longer possible)
var fired: Dictionary = {}     # event id -> true
var seen: Dictionary = {}      # tag -> the most such cards ever on the map
var broken: Dictionary = {}    # nation -> times it collapsed to the player
var my_collapses: int = 0
var arrived: Dictionary = {}   # objective id -> how many got there
var result: int = 0            # 1 won, -1 lost
var fail_text: String = ""
# For the map screen, which empties them: [speaker, line], and things to show.
var radio: Array = []
var news: Array = []           # [["done"|"new"|"bonus"|"strike"|"defect"|"arrive", data], ...]

static func create(w: MapWar) -> StoryMission:
	if WorldMap.STORY_CHAPTER <= 0 or WorldMap.MISSION.is_empty():
		return null
	var m := StoryMission.new()
	m.war = w
	m.def = WorldMap.MISSION
	m._count_tags()
	return m

func _me() -> String:
	return war.campaign.player_nation

# ------------------------------------------------------------------- decks
# The tech this mission allows: applied to the piles before the first draw.
static func apply_deck(p: Player, rule: Dictionary) -> void:
	if rule.has("only"):
		p.DrawPile.clear()
		p.DiscardPile.clear()
		p.Hand.clear()
		_add_cards(p, rule["only"])
	var ban: Array = rule.get("ban", [])
	for pile in [p.DrawPile, p.DiscardPile, p.Hand]:
		for c in (pile as Array).duplicate():
			if ban.has((c as Card).card_name):
				(pile as Array).erase(c)
	if rule.has("add"):
		_add_cards(p, rule["add"])
	p.DrawPile.shuffle()

static func _add_cards(p: Player, counts: Dictionary) -> void:
	for cn in counts.keys():
		for i in range(int(counts[cn])):
			var c := p._base_card_by_name(str(cn))
			if c != null:
				p.DrawPile.append(c)

static func deck_rule(nation: String) -> Dictionary:
	return (WorldMap.MISSION.get("decks", {}) as Dictionary).get(nation, {})

# ------------------------------------------------------------------ queries
func objectives() -> Array:
	return (def.get("objectives", []) as Array) + added

func bonuses() -> Array:
	return def.get("bonus", [])

func fails() -> Array:
	return def.get("fail", [])

static func _hex(xy: Array) -> Vector2i:
	return Vector2i(int(xy[0]), int(xy[1]))

func tagged(tag: String) -> Array:
	var out: Array = []
	for k in war.units.keys():
		if str((war.units[k]["card"] as Card).get_meta("tag", "")) == tag and war.card_hp(war.units[k]["card"]) > 0:
			out.append(MapWar.key_to_hex(k))
	return out

func _tag_on_its_way(tag: String) -> bool:
	for r in war.pending:
		if str((r as Dictionary).get("tag", "")) == tag:
			return true
	return false

func _cities_owned(o: Dictionary) -> int:
	var n := 0
	for city in o.get("cities", []):
		var h := _hex(city["hex"])
		if war.campaign.owner_of(h.x, h.y) == _me():
			n += 1
	return n

# [how far along, how much is needed]
func progress(o: Dictionary) -> Array:
	match str(o.get("type", "")):
		"conquer":
			var left := 0
			for nm in war.campaign.alive_nations():
				if str(nm) != _me() and (not o.has("nation") or str(o["nation"]) == str(nm)):
					left += war.campaign.tile_count(str(nm))
			return [0 if left > 0 else 1, 1]
		"break":
			# a nation wiped out has broken for good
			if not war.alive(str(o["nation"])):
				return [int(o["n"]), int(o["n"])]
			return [mini(int(broken.get(str(o["nation"]), 0)), int(o["n"])), int(o["n"])]
		"land":
			return [mini(war.campaign.tile_count(_me()), int(o["n"])), int(o["n"])]
		"capture":
			return [_cities_owned(o), (o["cities"] as Array).size()]
		"destroy":
			var all := int(seen.get(str(o["tag"]), 0))
			if all == 0 or _tag_on_its_way(str(o["tag"])):
				return [0, maxi(all, 1)]
			return [all - tagged(str(o["tag"])).size(), all]
		"survive":
			return [mini(war.turn - 1, int(o["n"])), int(o["n"])]
		"reach":
			return [mini(int(arrived.get(str(o["id"]), 0)), int(o.get("n", 1))), int(o.get("n", 1))]
		"bank":
			return [mini((war.players[_me()] as Player).Influence, int(o["n"])), int(o["n"])]
	return [0, 1]

func is_done(o: Dictionary) -> bool:
	return bool(done.get(str(o.get("id", "")), false))

func fail_state(f: Dictionary) -> Array: # [is it lost, short status]
	match str(f.get("type", "")):
		"turns":
			var left := int(f["n"]) - war.turn + 1
			return [left <= 0, "%d turn%s left" % [maxi(left, 0), "" if left == 1 else "s"]]
		"protect":
			var tag := str(f["tag"])
			var had := int(seen.get(tag, 0))
			var here := tagged(tag).size() + _arrived_with(tag)
			if had == 0 or _tag_on_its_way(tag):
				return [false, ""]
			return [here <= 0 if bool(f.get("all", false)) else here < had, "%d of %d left" % [here, had]]
		"keep":
			var total: int = (f["cities"] as Array).size()
			var held := _cities_owned(f)
			return [held < total, "" if total == 1 else "%d of %d held" % [held, total]]
		"collapses":
			return [my_collapses >= int(f["n"]), "%d of %d" % [my_collapses, int(f["n"])]]
	return [false, ""]

# Convoys that got where they were going leave the map: they count as safe.
func _arrived_with(tag: String) -> int:
	var n := 0
	for o in objectives() + bonuses():
		if str(o.get("type", "")) == "reach" and str(o["tag"]) == tag:
			n += int(arrived.get(str(o["id"]), 0))
	return n

# Hexes worth marking on the map: [[hex, "goal" | "target" | "guard"], ...]
func marks() -> Array:
	var out: Array = []
	for o in objectives() + bonuses():
		if is_done(o) or failed_bonus.has(str(o.get("id", ""))):
			continue
		match str(o["type"]):
			"capture":
				for city in o["cities"]:
					var h := _hex(city["hex"])
					if war.campaign.owner_of(h.x, h.y) != _me():
						out.append([h, "goal"])
			"destroy":
				for h in tagged(str(o["tag"])):
					out.append([h, "target"])
			"reach":
				out.append([_hex(o["city"]["hex"]), "goal"])
				for h in tagged(str(o["tag"])):
					out.append([h, "guard"])
	for f in fails():
		if str(f["type"]) == "protect":
			for h in tagged(str(f["tag"])):
				out.append([h, "guard"])
		elif str(f["type"]) == "keep":
			for city in f["cities"]:
				out.append([_hex(city["hex"]), "guard"])
	return out

# ------------------------------------------------------------------ running
func note_collapse(loser: String, winner: String) -> void:
	if loser == _me():
		my_collapses += 1
	elif winner == _me():
		broken[loser] = int(broken.get(loser, 0)) + 1

# Bring everything up to date. Call after anything that changes the war; cheap.
func update() -> void:
	if result != 0:
		return
	for i in range(8): # an event can finish an objective, which can fire another event
		_count_tags()
		_check_arrivals()
		_check_objectives()
		if not _fire_events():
			break
	if result == 0:
		_check_result()
	war.campaign.mission_result = result

func _count_tags() -> void:
	var now := {}
	for k in war.units.keys():
		var tag := str((war.units[k]["card"] as Card).get_meta("tag", ""))
		if tag != "":
			now[tag] = int(now.get(tag, 0)) + 1
	for tag in now.keys():
		seen[tag] = maxi(int(seen.get(tag, 0)), int(now[tag]) + _arrived_with(tag))

func _check_arrivals() -> void:
	for o in objectives() + bonuses():
		if str(o["type"]) != "reach" or is_done(o):
			continue
		var goal := _hex(o["city"]["hex"])
		for h in tagged(str(o["tag"])):
			if MapCampaign.hex_distance(h, goal) > REACH:
				continue
			var id := str(o["id"])
			arrived[id] = int(arrived.get(id, 0)) + 1
			news.append(["arrive", h])
			# safe: it leaves the war, at no cost
			var k := MapCampaign.key_of(h.x, h.y)
			(war.players[str(war.units[k]["owner"])] as Player).MapCards.erase(war.units[k]["card"])
			war.units.erase(k)

func _check_objectives() -> void:
	for o in objectives():
		if is_done(o):
			continue
		var pr := progress(o)
		if int(pr[0]) >= int(pr[1]):
			done[str(o["id"])] = true
			news.append(["done", str(o["text"])])
	for b in bonuses():
		var id := str(b["id"])
		if is_done(b) or failed_bonus.has(id):
			continue
		if b.has("by") and war.turn > int(b["by"]):
			failed_bonus[id] = true
			continue
		if str(b["type"]) == "keepsafe": # settled when the mission is won
			if bool(fail_state({"type": "protect", "tag": b["tag"]})[0]):
				failed_bonus[id] = true
			continue
		if str(b["type"]) == "intact":
			if my_collapses > 0:
				failed_bonus[id] = true
			continue
		var pr2 := progress(b)
		if int(pr2[0]) >= int(pr2[1]):
			_win_bonus(b)

func _win_bonus(b: Dictionary) -> void:
	done[str(b["id"])] = true
	var reward: Dictionary = b.get("reward", {})
	_give(_me(), reward)
	news.append(["bonus", str(b["text"])])

func _give(nation: String, what: Dictionary) -> void:
	if not war.players.has(nation):
		return
	var p: Player = war.players[nation]
	p.Influence += int(what.get("influence", 0))
	p.MoneySupply = maxi(0, p.MoneySupply + int(what.get("money", 0)))
	p.BioSupply = maxi(0, p.BioSupply + int(what.get("bio", 0)))
	if what.has("hp"):
		p.MaxHitPoints = maxi(1, p.MaxHitPoints + int(what["hp"]))
		p.HitPoints = clampi(p.HitPoints + int(what["hp"]), 1, p.MaxHitPoints)

func _due(w: Dictionary) -> bool:
	if w.has("turn") and war.turn < int(w["turn"]):
		return false
	if w.has("done") and not bool(done.get(str(w["done"]), false)):
		return false
	if w.has("collapse"):
		var nm := str(w["collapse"])
		if nm == _me():
			if my_collapses < int(w.get("n", 1)):
				return false
		elif war.alive(nm) and int(broken.get(nm, 0)) < int(w.get("n", 1)):
			return false
	if w.has("lost"):
		var tag := str(w["lost"])
		if int(seen.get(tag, 0)) == 0 or tagged(tag).size() + _arrived_with(tag) >= int(seen[tag]):
			return false
	return true

func _fire_events() -> bool:
	var any := false
	var i := 0
	for e in def.get("events", []):
		var id := str((e as Dictionary).get("id", "e%d" % i))
		i += 1
		if fired.has(id) or not _due(e.get("when", {})):
			continue
		fired[id] = true
		any = true
		for line in e.get("radio", []):
			radio.append([str(line[0]), str(line[1])])
		for step in e.get("do", []):
			_do(step)
	return any

func _do(step: Dictionary) -> void:
	if step.has("extras"):
		for pl in war.place_extras(step["extras"]):
			news.append(["land", pl])
		_count_tags()
	if step.has("give"):
		for nm in (step["give"] as Dictionary).keys():
			_give(str(nm), step["give"][nm])
	if step.has("objective"):
		added.append((step["objective"] as Dictionary).duplicate(true))
		news.append(["new", str(step["objective"]["text"])])
	if step.has("defect"):
		news.append(["defect", _defect(step["defect"])])
	if step.has("strike"):
		var s: Dictionary = step["strike"]
		var ll: Array = s["near"]
		var at := WorldMap.hex_for_latlon(float(ll[0]), float(ll[1]))
		war.scripted_strike(str(s.get("by", "")), str(s.get("card", "Missile")), at)
		news.append(["strike", [at, str(s.get("card", "Missile"))]])
	if step.has("cards"):
		var p: Player = war.players[_me()]
		for cn in (step["cards"] as Dictionary).keys():
			for i in range(int(step["cards"][cn])):
				var c := p._base_card_by_name(str(cn))
				if c != null:
					p.Hand.append(c)

# Every hex of `from` within `radius` of a point goes over to `to`, cards and all
# (its flag's hex excepted). Returns the hexes.
func _defect(d: Dictionary) -> Array:
	var from := str(d["from"])
	var to := str(d["to"])
	var ll: Array = d["near"]
	var at := WorldMap.hex_for_latlon(float(ll[0]), float(ll[1]))
	var out: Array = []
	if not war.players.has(to) or not war.alive(from):
		return out
	var flag := war.campaign.capital_site(from)
	for h in war.hexes_within(at, int(d.get("radius", 2))):
		var t := h as Vector2i
		if t == flag or war.campaign.owner_of(t.x, t.y) != from:
			continue
		var k := MapCampaign.key_of(t.x, t.y)
		war.campaign.owner[k] = to
		out.append(t)
		if war.units.has(k) and str(war.units[k]["owner"]) == from:
			var card: Card = war.units[k]["card"]
			(war.players[from] as Player).MapCards.erase(card)
			(war.players[to] as Player).MapCards.append(card)
			war.units[k]["owner"] = to
	return out

func _check_result() -> void:
	for f in fails():
		if bool(fail_state(f)[0]):
			result = -1
			fail_text = str(f.get("text", ""))
			break
	var all := true
	for o in objectives():
		if not is_done(o):
			all = false
	if all: # done is done, even on the very turn time runs out
		result = 1
		fail_text = ""
		for b in bonuses():
			if str(b["type"]) in ["keepsafe", "intact"] and not failed_bonus.has(str(b["id"])):
				_win_bonus(b)

# How many of the mission's bonus objectives were met: [won, all].
func bonus_score() -> Array:
	var n := 0
	for b in bonuses():
		if is_done(b):
			n += 1
	return [n, bonuses().size()]

# --------------------------------------------------------------- save/load
func to_data() -> Dictionary:
	return {"added": added.duplicate(true), "done": done.duplicate(), "failed_bonus": failed_bonus.duplicate(),
		"fired": fired.duplicate(), "seen": seen.duplicate(), "broken": broken.duplicate(), "my_collapses": my_collapses,
		"arrived": arrived.duplicate(), "result": result, "fail_text": fail_text}

func load_data(d: Dictionary) -> void:
	for key in ["done", "failed_bonus", "fired", "seen", "broken", "arrived"]:
		set(key, (d.get(key, {}) as Dictionary).duplicate())
	added = (d.get("added", []) as Array).duplicate(true)
	my_collapses = int(d.get("my_collapses", 0))
	result = int(d.get("result", 0))
	fail_text = str(d.get("fail_text", ""))
	war.campaign.mission_result = result
