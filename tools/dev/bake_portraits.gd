extends SceneTree
# Renders every card's 3D model in every nation's colours to Assets/Portraits/<card>/<nation>.webp
# (256 px, transparent), for the hand, shop and hover cards. Rerun after changing a model:
#   godot --path . -s tools/dev/bake_portraits.gd        (CARDS=Tank,Nuke for some)
func _initialize() -> void:
	_run()

func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(768, 768)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -48, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	vp.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_color = Color(0.6, 0.78, 1.0)
	rim.light_energy = 0.9
	vp.add_child(rim)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_radius = 0.4
	env.ssao_intensity = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://Assets/Shaders/map3d/unit.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var node := MultiMeshInstance3D.new()
	node.material_override = mat
	node.multimesh = mm
	vp.add_child(node)
	var cards: Array = UnitModels.ALL + ["Missile", "Nuke"]
	if OS.get_environment("CARDS") != "":
		cards = Array(OS.get_environment("CARDS").split(","))
	for cn in cards:
		var mesh := UnitModels.mesh_for(cn)
		mm.instance_count = 0
		mm.mesh = mesh
		mm.instance_count = 1
		var building: bool = cn in ["Wall", "Barracks", "Housing", "Factory", "Corporation", "Airport", "Hospital", "Interceptor"]
		var basis := Basis(Vector3.UP, -0.75 if not building else -0.62)
		mm.set_instance_transform(0, Transform3D(basis, Vector3.ZERO))
		# frame it: fit the model's points in view
		var dir := Vector3(0, 0.62, 1.0).normalized()
		var pts := mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var right := Vector3.RIGHT
		var up := dir.cross(right).normalized()
		var lo := Vector2(INF, INF)
		var hi := -lo
		var i := 0
		while i < pts.size():
			var p := basis * pts[i]
			var q := Vector2(p.dot(right), p.dot(up))
			lo = lo.min(q)
			hi = hi.max(q)
			i += 3
		var mid := (lo + hi) * 0.5
		var half := maxf(hi.x - lo.x, hi.y - lo.y) * 0.5
		var target := right * mid.x + up * mid.y
		cam.look_at_from_position(target + dir * (half * 1.13 / tan(deg_to_rad(13.0)) + 0.5), target, Vector3.UP)
		for n in WorldMap.NATION_STYLE.keys():
			var c := Color.html(WorldMap.NATION_STYLE[n]["color"]).srgb_to_linear()
			mm.set_instance_custom_data(0, Color(c.r, c.g, c.b, 0.0))
			for f in range(3):
				await process_frame
			RenderingServer.force_draw(false)
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.fix_alpha_edges()
			img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
			DirAccess.make_dir_recursive_absolute("res://Assets/Portraits/" + cn)
			img.save_webp("res://Assets/Portraits/%s/%s.webp" % [cn, n], true, 0.92)
	print("portraits baked")
	quit()
