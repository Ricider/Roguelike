extends SceneTree
# Bakes the small textures the 3D map's shaders read (rerun after changing them, then
# let Godot import):  godot --path . -s tools/dev/bake_map3d.gd
#   Assets/UI/map3d/noise.png   three seamless noises (r, g, b)
#   Assets/UI/map3d/digits.png  0-9 and x for the plates over the cards
func _initialize() -> void:
	_run()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://Assets/UI/map3d")
	var size := 512
	var ch: Array = []
	for i in range(3):
		var n := FastNoiseLite.new()
		n.seed = 11 + i * 7
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 5
		ch.append(n.get_seamless_image(size, size, false, false, 0.2, true))
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			img.set_pixel(x, y, Color(ch[0].get_pixel(x, y).r, ch[1].get_pixel(x, y).r, ch[2].get_pixel(x, y).r))
	img.save_png("res://Assets/UI/map3d/noise.png")
	var cw := 114
	var chh := 150
	var vp := SubViewport.new()
	vp.size = Vector2i(cw * 11, chh)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var font: Font = load("res://Assets/Fonts/AtkinsonHyperlegible-Bold.ttf")
	for i in range(11):
		var l := Label.new()
		l.text = "0123456789x"[i]
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 148)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_constant_override("outline_size", 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.position = Vector2(i * cw, -18)
		l.size = Vector2(cw, chh + 36)
		vp.add_child(l)
	for i in range(4):
		await process_frame
	RenderingServer.force_draw(false)
	vp.get_texture().get_image().save_png("res://Assets/UI/map3d/digits.png")
	print("baked")
	quit()
