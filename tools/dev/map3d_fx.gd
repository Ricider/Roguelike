extends SceneTree
# Dev helper: pictures of the 3D map's battle effects at chosen moments.
#   OUT=/tmp/x godot --path . --resolution 1600x900 -s tools/dev/map3d_fx.gd
#   ONLY=shots,nuke picks some of: shots, boom, icpt, blast, nuke, zones, walk, scars
var gc = null
var v = null

func _initialize() -> void:
	_run()

func _want(n: String) -> bool:
	var o := OS.get_environment("ONLY")
	return o == "" or n in o.split(",")

# let `sec` of the view's own clock pass, then take a picture
func _at(t0: float, sec: float, name: String) -> void:
	while v._clock < t0 + sec:
		await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OS.get_environment("OUT") + "_" + name + ".png")

func _run() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	gs.start_map_campaign("Horde", "europe")
	change_scene_to_file("res://scenes/WorldMap.tscn")
	for i in range(30):
		await process_frame
	gc = current_scene
	v = gc._view
	var w: MapWar = gc._war
	for k in w.units.keys().duplicate():
		w._remove(k)
	var c := Vector2i(19, 26)
	var put := func(nm: String, card: String, t: Vector2i) -> void:
		w._put(nm, gc._human()._base_card_by_name(card), t)
	var mine := ["Tank", "Infantry", "Rocket Launcher", "Drone", "Artilery", "Fighter Jet", "Anti Aircraft"]
	for i in range(7):
		put.call("Horde", mine[i], c + Vector2i(-3 - (i % 2), i - 3))
	for i in range(6):
		put.call("Coalition Army", ["Infantry", "Tank", "Wall", "Interceptor", "Special Ops", "Factory"][i], c + Vector2i(2 + (i % 2), i - 3))
	v.center_on(c, v.zoom_for_hex_size(58.0))
	for i in range(20):
		await process_frame
	var t0: float = v._clock
	if _want("shots"):
		var kinds := ["shot_cannon", "shot_rifle", "shot_rocket", "shot_laser", "shot_cannon", "missile", "shot_flak"]
		for i in range(7):
			v.add_shot(c + Vector2i(-3 - (i % 2), i - 3), c + Vector2i(2 + (mini(i, 5) % 2), mini(i, 5) - 3), kinds[i], 1.0)
		await _at(t0, 0.12, "shots0")
		await _at(t0, 0.55, "shots1")
	if _want("boom"):
		t0 = v._clock
		v.add_boom(c + Vector2i(2, -3), true, 0.0)
		v.add_boom(c + Vector2i(3, 0), false, 0.0)
		v.add_wreck(c + Vector2i(0, 1), "Tank", "Coalition Army", 0.0)
		v.add_number(c + Vector2i(3, 0), "-8", Color(1, 0.45, 0.4), 0.0)
		await _at(t0, 0.10, "boom0")
		await _at(t0, 0.42, "boom1")
	if _want("icpt"):
		t0 = v._clock
		v.add_item_flight(c + Vector2i(-4, 0), c + Vector2i(2, -1), false, 1.0)
		v.add_intercept(c + Vector2i(3, 0), c + Vector2i(2, -1), 1.0)
		await _at(t0, 0.75, "icpt0")
		await _at(t0, 1.12, "icpt1")
	if _want("blast"):
		t0 = v._clock
		v.add_blast(c + Vector2i(2, -1), 1, false, 0.0)
		await _at(t0, 0.25, "blast")
	if _want("walk"):
		t0 = v._clock
		v.animate_move([c + Vector2i(-3, -3), c + Vector2i(-2, -3), c + Vector2i(-1, -3), c + Vector2i(0, -3)], 0.8)
		var sea := Vector2i(-1, -1)
		for h in w.hexes_within(c, 14):
			if not WorldMap.is_land(h.x, h.y):
				sea = h
				break
		w._put("Horde", Tank.new(), sea)
		v.center_on(sea, v.zoom_for_hex_size(58.0))
		await _at(t0, 0.6, "walk")
		v.center_on(c, v.zoom_for_hex_size(58.0))
	if _want("scars"):
		w.scars[MapCampaign.key_of(c.x, c.y)] = "ruins"
		for h in w.hexes_within(c + Vector2i(0, 3), 1):
			w.scars[MapCampaign.key_of(h.x, h.y)] = "wasteland"
		v.redraw_layers()
		await _at(v._clock, 0.4, "scars")
	if _want("zones"):
		gc._pick_mover(MapCampaign.key_of(c.x - 3, c.y - 3))
		v.hovered = c
		await _at(v._clock, 0.3, "zones")
		gc._clear_selection()
	if _want("nuke"):
		v.center_on(c, v.zoom_for_hex_size(40.0))
		t0 = v._clock
		v.add_blast(c + Vector2i(1, 0), 4, true, 0.0)
		await _at(t0, 0.20, "nuke0")
		await _at(t0, 1.0, "nuke1")
		await _at(t0, 2.6, "nuke2")
	quit()
