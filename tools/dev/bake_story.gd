extends SceneTree
# Renders the story's pictures from the 3D map: each chapter's own map, its faction at
# the front, a different light each time. Writes Assets/Story3D/<image>.webp, and a
# picture of every map for the New Game chooser (Assets/Story3D/maps/<id>.webp).
#   godot --path . --resolution 1600x900 -s tools/dev/bake_story.gd      (IMAGES=ch1,defeat for some)
const MOODS := ["dawn", "day", "storm", "dusk", "night"]

func _initialize() -> void:
	_run()

func _maps() -> void:
	DirAccess.make_dir_recursive_absolute("res://Assets/Story3D/maps")
	for id in WorldMap.MAPS:
		WorldMap.use_map(id)
		var c := MapCampaign.new(str(WorldMap.nations()[0]["name"]))
		c.owner = {} # just the land
		var v := WorldMapView.new()
		v.cinematic = true
		v.cinematic_pitch = 72.0
		root.add_child(v)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.set_campaign(c)
		await process_frame
		v.zoom = 1.0
		v._focus = Vector2(WorldMap.GRID_W * 1.7320508 * 0.5, WorldMap.GRID_H * 0.75)
		v._cam_dirty = true
		for f in range(20):
			await process_frame
		RenderingServer.force_draw(false)
		var img := v._scene.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(560, 315, Image.INTERPOLATE_LANCZOS)
		img.save_webp("res://Assets/Story3D/maps/%s.webp" % id, true, 0.9)
		v.queue_free()
		await process_frame

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://Assets/Story3D")
	var only := OS.get_environment("IMAGES")
	if only == "" or only == "maps":
		await _maps()
	var jobs: Array = [] # [image, map, faction, mood, ruined]
	for ci in range(StoryText.ORDER.size()):
		var cid: String = StoryText.ORDER[ci]
		var who := str(StoryText.campaign(cid)["faction"])
		for n in range(1, StoryText.count(cid) + 1):
			jobs.append([str(StoryText.chapter(cid, n)["image"]), StoryText.map_id(cid, n), who, MOODS[(ci * 2 + n - 1) % MOODS.size()], false])
		jobs.append([str(StoryText.epilogue(cid)["image"]), StoryText.map_id(cid, StoryText.count(cid)), who, "dawn", false])
		jobs.append([str(StoryText.defeat(cid)["image"]), StoryText.map_id(cid, 1), who, "ruin", true])
	var done: Dictionary = {}
	for i in range(jobs.size()):
		var j: Array = jobs[i]
		if done.has(j[0]) or (only != "" and not (j[0] in only.split(","))):
			continue
		done[j[0]] = true
		var d := Diorama.new()
		d.map_id = j[1]
		d.hero = j[2]
		d.mood = j[3]
		d.fights = false
		d.seed_n = 100 + i * 7
		d.pitch = [24.0, 32.0, 28.0, 36.0][i % 4]
		d.hex_px = [120.0, 92.0, 140.0, 104.0][i % 4]
		root.add_child(d)
		for f in range(25):
			await process_frame
		if j[4]:
			d.burn()
			await create_timer(0.9).timeout
		elif j[3] != "dawn" or i % 2 == 0:
			d.volley(1.3)
			await create_timer(1.15).timeout
		RenderingServer.force_draw(false)
		var img := d.view._scene.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		img.save_webp("res://Assets/Story3D/%s.webp" % j[0], true, 0.86)
		d.queue_free()
		await process_frame
		await process_frame
	print("story pictures: ", done.size())
	quit()
