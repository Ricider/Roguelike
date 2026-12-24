# A live 3D battlefield for the main menu (and the baked story pictures): a stretch of
# the real map with two armies facing each other over a border, a low camera drifting
# along the front, and shots flying. Only for show: nothing here is a game being played.
extends Control
class_name Diorama

var view: WorldMapView = null
var _war: MapWar = null
var _focus := Vector2.ZERO
var _t := 0.0
var _next := 1.5
var _rng := RandomNumberGenerator.new()
var _a: Array = [] # keys of the units on each side of the front
var _b: Array = []
var fights := true
var mood := "dawn"
var map_id := "europe"
var hero := "" # stage a front of this nation's ("" = anybody's)
var seed_n := 0
var hex_px := 96.0
var pitch := 30.0
var ruined := false # after a defeat: wrecks and fires instead of an army

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if seed_n == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_n
	WorldMap.use_map(map_id)
	var c := MapCampaign.new(str(WorldMap.nations()[0]["name"]))
	_war = MapWar.new()
	_war.setup(c, func(_nm): return Player.new(100, 200, 200), Player.new(100, 200, 200))
	for k in _war.units.keys():
		_war._remove(k)
	view = WorldMapView.new()
	view.cinematic = true
	view.cinematic_pitch = pitch
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_war(_war)
	_stage(c)
	view.set_campaign(c)
	view._focus = _focus
	(func(): if view._scene != null: view._scene.set_mood(mood)).call_deferred()

# Line both sides of a border with units and put some buildings behind them.
func _stage(c: MapCampaign) -> void:
	var front: Array = []
	for k in c.owner.keys():
		var t := MapWar.key_to_hex(k)
		if WorldMap.terrain_at(t.x, t.y) == WorldMap.MOUNTAIN:
			continue
		for nb in MapCampaign.wrapped_neighbors(t):
			var o := c.owner_of(nb.x, nb.y)
			if o != "" and o != c.owner[k] and (hero == "" or c.owner[k] == hero or o == hero):
				front.append(t)
				break
	if front.is_empty():
		front = [c.capital_site(str(c.owner.values()[0]))]
	# somewhere with room: the hex with most land round it out of a few picks
	var best := Vector2i(front[0])
	var score := -1.0
	for i in range(30):
		var t: Vector2i = front[_rng.randi() % front.size()]
		var n := 0.0
		for h in _war.hexes_within(t, 5):
			var ter := WorldMap.terrain_at(h.x, h.y)
			n += 1.0 if ter == WorldMap.GRASSLAND or ter == WorldMap.DESERT or ter == WorldMap.SNOW else (0.6 if ter == WorldMap.OCEAN else 0.4)
		if n > score:
			score = n
			best = t
	var mine := c.owner_of(best.x, best.y)
	var army := ["Tank", "Infantry", "Artilery", "Tank", "Special Ops", "Rocket Launcher", "Anti Aircraft", "Howitzer", "Drone", "Fighter Jet", "Infantry"]
	var town := ["Barracks", "Housing", "Factory", "Corporation", "Interceptor", "Wall", "Airport", "Hospital"]
	var p := Player.new(1, 1, 1)
	for h in _war.hexes_within(best, 8):
		var o := c.owner_of(h.x, h.y)
		if o == "" or _war.units.has(MapCampaign.key_of(h.x, h.y)) or h == c.capital_site(o) or WorldMap.terrain_at(h.x, h.y) == WorldMap.MOUNTAIN:
			continue
		var edge := 99
		for q in front:
			if c.owner_of(q.x, q.y) != o:
				edge = mini(edge, MapCampaign.hex_distance(h, q))
		var id := ""
		if edge <= 2 and _rng.randf() < 0.62:
			id = army[_rng.randi() % army.size()]
		elif edge > 2 and _rng.randf() < 0.20:
			id = town[_rng.randi() % town.size()]
		if id == "":
			continue
		_war._put(o, p._base_card_by_name(id), h)
		var k := MapCampaign.key_of(h.x, h.y)
		if id in army:
			(_a if o == mine else _b).append(k)
			# face the other side
			var foe: Vector2i = h
			var fd := 99
			for q in front:
				if c.owner_of(q.x, q.y) != o and MapCampaign.hex_distance(h, q) < fd:
					fd = MapCampaign.hex_distance(h, q)
					foe = q
			view._face(h, foe)
	var ctr := WorldMapView._unit_center(best.x, best.y)
	_focus = ctr + Vector2(0, -0.8)

func _process(delta: float) -> void:
	_t += delta
	view._focus = _focus + Vector2(sin(_t * 0.045) * 6.0, sin(_t * 0.031) * 0.9)
	view.zoom = view.zoom_for_hex_size(hex_px)
	view._cam_dirty = true
	if not fights or _t < _next or _a.is_empty() or _b.is_empty():
		return
	_next = _t + _rng.randf_range(0.5, 1.3)
	var from: String = (_a if _rng.randf() < 0.5 else _b).pick_random()
	fire(from)

# Everything opens up at once, spread over `sec` (for a picture).
func volley(sec: float) -> void:
	for k in _a + _b:
		if _rng.randf() < 0.42:
			get_tree().create_timer(_rng.randf() * sec).timeout.connect(fire.bind(k))

func burn() -> void: # leave the hero's side in flames
	for k in _a + _b:
		if hero != "" and str(_war.units[k]["owner"]) != hero:
			continue
		var card: Card = _war.units[k]["card"]
		var t := MapWar.key_to_hex(k)
		_war._remove(k)
		view.effects.append({"kind": "wreck", "to": t, "t0": view._clock - 1.0, "dur": 1e6, "until": 0.0, "name": card.card_name, "owner": hero})
		_war.scars[k] = "ruins"
		if _rng.randf() < 0.4:
			view.add_boom(t, true, _rng.randf() * 1.0)
	view.redraw_layers()

func fire(from: String) -> void:
	var foes: Array = _b if from in _a else _a
	var a := MapWar.key_to_hex(from)
	var near: Array = foes.filter(func(k): return MapCampaign.hex_distance(a, MapWar.key_to_hex(k)) <= 6)
	if near.is_empty():
		return
	var b := MapWar.key_to_hex(near[_rng.randi() % near.size()])
	var sfx: String = {"Tank": "shot_cannon", "Artilery": "shot_cannon", "Howitzer": "shot_cannon", "Rocket Launcher": "shot_rocket", "Drone": "shot_laser",
		"Fighter Jet": "missile", "Anti Aircraft": "shot_flak"}.get((_war.units[from]["card"] as Card).card_name, "shot_rifle")
	view.add_shot(a, b, sfx, 0.75)
	view.add_boom(b, _rng.randf() < 0.35, 0.75)
