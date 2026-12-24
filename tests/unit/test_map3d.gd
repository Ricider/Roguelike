extends GutTest
# The 3D map: its models and pictures, and the tilted camera's maths. (The scene itself
# is not built headless; see tools/dev/map3d_shot.gd for pictures of it.)

func after_each() -> void:
	WorldMap.use_map("world")

func _view(map_id: String = "europe") -> WorldMapView:
	WorldMap.use_map(map_id)
	var v := WorldMapView.new()
	add_child_autofree(v)
	v.size = Vector2(1400, 800)
	v.center_on(Vector2i(20, 20), v.zoom_for_hex_size(40.0))
	return v

func test_every_card_has_a_model_and_a_light_one():
	for c in CardFactory.all_card_types() + [Howitzer.new()]:
		var full := UnitModels.mesh_for(c.card_name)
		var lite := UnitModels.mesh_for(c.card_name, true)
		var n: int = (full.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var m: int = (lite.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		assert_true(UnitModels.ALL.has(c.card_name), "%s is in the list of models" % c.card_name)
		assert_gt(n, 200, "%s has a real model" % c.card_name)
		assert_lt(m, n, "%s is lighter from afar" % c.card_name)
		var box := full.get_aabb()
		assert_between(maxf(box.size.x, box.size.z), 0.5, 1.7, "%s fits its hex" % c.card_name)

func test_every_card_has_portraits_and_every_nation_a_flag():
	for n in WorldMap.NATION_STYLE.keys():
		assert_true(ResourceLoader.exists("res://Assets/Players/%s/flag_hd.svg" % n), "%s flag" % n)
		for c in CardFactory.all_card_types() + [Howitzer.new(), Missile.new(), Nuke.new()]:
			assert_true(ResourceLoader.exists("res://Assets/Portraits/%s/%s.webp" % [c.card_name, n]), "%s of %s" % [c.card_name, n])
	for m in Modifier.all_modifiers():
		assert_true(ResourceLoader.exists("res://Assets/UI/modifiers/%s.svg" % (m as Modifier).modifier_name), (m as Modifier).modifier_name)

func test_story_pictures_exist():
	for cid in StoryText.ORDER:
		for n in range(1, StoryText.count(cid) + 1):
			assert_true(ResourceLoader.exists("res://Assets/Story3D/%s.webp" % StoryText.chapter(cid, n)["image"]), "%s %d" % [cid, n])

func test_screen_and_ground_agree():
	var v := _view()
	for p in [Vector2(0, 0), Vector2(1400, 0), Vector2(700, 400), Vector2(20, 780), Vector2(1390, 790)]:
		var g := v.ground_at(p)
		assert_almost_eq(v.project(Vector3(g.x, MapScene3D.LAND_Y, g.y)), p, Vector2(0.05, 0.05), "there and back from %s" % p)
	assert_almost_eq(v.ground_at(v.size * 0.5), v._focus, Vector2(0.001, 0.001), "the focus is in the middle")

func test_zoom_keeps_the_ground_under_the_cursor():
	var v := _view()
	var at := Vector2(1000, 250)
	var g := v.ground_at(at)
	v.zoom_by(1.5, at)
	assert_almost_eq(v.ground_at(at), g, Vector2(0.01, 0.01))

func test_box_selection_uses_the_tilted_view():
	var v := _view()
	var c := MapCampaign.new("Horde")
	var w := MapWar.new()
	w.setup(c, func(_n): return Player.new(1, 1, 1), Player.new(1, 1, 1))
	for k in w.units.keys():
		w._remove(k)
	w._put("Horde", Tank.new(), Vector2i(20, 20))
	w._put("Horde", Tank.new(), Vector2i(26, 20))
	v.war = w
	var p := v.screen_pos(Vector2i(20, 20))
	assert_eq(v.units_in_rect(Rect2(p - Vector2(30, 30), Vector2(60, 60)), "Horde"), ["20,20"])

func test_marching_cards_follow_their_path():
	var v := _view()
	var c := MapCampaign.new("Horde")
	var w := MapWar.new()
	w.setup(c, func(_n): return Player.new(1, 1, 1), Player.new(1, 1, 1))
	for k in w.units.keys():
		w._remove(k)
	w._put("Horde", Tank.new(), Vector2i(22, 20))
	v.war = w
	v.animate_move([Vector2i(20, 20), Vector2i(21, 20), Vector2i(22, 20)], 1.0)
	var start: Array = v._walker_at("22,20")
	assert_almost_eq((start[0] as Vector3).x, v.world_pos(Vector2i(20, 20)).x, 0.01, "sets off where it was")
	assert_almost_eq(float(start[1]), 0.0, 0.01, "heading east")
	v._clock += 1.0
	assert_almost_eq((v._walker_at("22,20")[0] as Vector3).x, v.world_pos(Vector2i(21, 20)).x, 0.01, "one hex a second")
	v._clock += 1.5
	v._process(0.0)
	assert_true(v.walks.is_empty(), "and arrives")
