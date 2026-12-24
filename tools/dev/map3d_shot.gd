extends SceneTree
# Dev helper: pictures of the 3D map. Stages every card type on the map, then saves
#   <OUT>_whole.png    the whole map        <OUT>_mid.png    a region
#   <OUT>_close.png    close up             <OUT>_models.png every model in a row
# OUT=/tmp/x MAP=europe godot --path . --resolution 1600x900 -s tools/dev/map3d_shot.gd
# ONLY=models,close picks some; AT=x,y the hex to look at.
var gc = null

func _initialize() -> void:
	_run()

func _shot(name: String) -> void:
	for i in range(6):
		await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OS.get_environment("OUT") + "_" + name + ".png")

func _want(name: String) -> bool:
	var o := OS.get_environment("ONLY")
	return o == "" or name in o.split(",")

func _run() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	var map := OS.get_environment("MAP") if OS.get_environment("MAP") != "" else "europe"
	gs.start_map_campaign("State Troops", map)
	change_scene_to_file("res://scenes/WorldMap.tscn")
	for i in range(30):
		await process_frame
	gc = current_scene
	var v = gc._view
	var w: MapWar = gc._war
	var home: Vector2i = gc._campaign().capital_site(gc._me())
	if OS.get_environment("AT") != "":
		var a := OS.get_environment("AT").split(",")
		home = Vector2i(int(a[0]), int(a[1]))
	if _want("whole"):
		v.zoom_by(0.01)
		await _shot("whole")
	if _want("mid"):
		v.center_on(home, v.zoom_for_hex_size(30.0))
		await _shot("mid")
	if _want("close"):
		v.center_on(home, v.zoom_for_hex_size(74.0))
		await _shot("close")
	if _want("models"):
		var spots: Array = []
		for h in w.hexes_within(home, 4):
			if WorldMap.is_land(h.x, h.y) and h != home and WorldMap.terrain_at(h.x, h.y) != "mountain":
				spots.append(h)
		spots.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
		var nations: Array = w.players.keys()
		var i := 0
		for nm in UnitModels.ALL:
			var k := MapCampaign.key_of(spots[i].x, spots[i].y)
			if w.units.has(k):
				w._remove(k)
			w._put(str(nations[i % nations.size()]), gc._human()._base_card_by_name(nm), spots[i])
			i += 1
			if i >= spots.size():
				break
		v.center_on(home, v.zoom_for_hex_size(88.0))
		await _shot("models")
	quit()
