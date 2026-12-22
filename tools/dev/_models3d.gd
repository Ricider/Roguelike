extends SceneTree
func _initialize() -> void:
	_run()
func _shot(name: String) -> void:
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OS.get_environment("OUT") + "_" + name + ".png")
func _run() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	gs.start_map_campaign("Horde", "europe")
	change_scene_to_file("res://scenes/WorldMap.tscn")
	for i in range(40):
		await process_frame
	var gc = current_scene
	var w: MapWar = gc._war
	for k in w.units.keys().duplicate():
		w._remove(k)
	var names := ["Tank", "Infantry", "Special Ops", "Artilery", "Howitzer", "Rocket Launcher", "Anti Aircraft", "Interceptor", "Drone",
		"Fighter Jet", "Bomber Jet", "Wall", "Barracks", "Housing", "Factory", "Corporation", "Airport"]
	var nations: Array = w.players.keys()
	var base := Vector2i(18, 22)
	var gsrc = gs
	for i in range(names.size()):
		var t := base + Vector2i((i % 6) * 2, (i / 6) * 2)
		var card: Card = gc._human()._base_card_by_name(names[i])
		w._put(str(nations[i % nations.size()]), card, t)
	gc._view.center_on(base + Vector2i(5, 2), 4.0)
	for j in range(30):
		await process_frame
	await _shot("all")
	gc._view.rotate_by(-60.0, 0.0)
	for j in range(5):
		await process_frame
	await _shot("rot")
	quit()
