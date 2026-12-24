# The 3D world behind WorldMapView: land, sea, forests, mountains, the cards' models,
# their plates and every effect, lit by a sun with shadows and drawn into a SubViewport.
# It only draws; the view owns the camera's position, the input and the game's state.
#
# World space is the view's map units: x east, z south, hex size 1 (centre to corner).
# Everything that covers the ground (owners, borders, zones, hover, scars) is computed
# in the shaders from two small per-hex textures, _hex_img and _zone_img. Cards are
# drawn with one MultiMesh per model. The world map wraps: its contents are drawn in
# three copies a map width apart, and copies out of sight are culled.
extends SubViewport
class_name MapScene3D

const LAND_Y := 0.16 # as in hexmap.gdshaderinc
const FOV := 32.0
const SHADER_DIR := "res://Assets/Shaders/map3d/"
const TERRAIN_ID := {"ocean": 0, "grassland": 1, "desert": 2, "mountain": 3, "snow": 4, "jungle": 5}
const ZONE_LAYERS := 4 # 0-2 range zones, 3 where the picked card may go
const LITE_PX := 27.0 # hexes smaller than this: light models, all of them
const PLATE_Y := {"Infantry": 0.78, "Special Ops": 0.78, "Tank": 0.86, "Artilery": 0.98, "Howitzer": 0.98, "Rocket Launcher": 0.98, "RocketLauncher": 0.98,
	"Anti Aircraft": 1.02, "Interceptor": 1.05, "Drone": 1.05, "Fighter Jet": 1.22, "Bomber Jet": 1.18, "Wall": 1.12, "Barracks": 0.88, "Housing": 0.72,
	"Factory": 1.08, "Corporation": 1.66, "Airport": 1.0, "Hospital": 0.98}

var cam: Camera3D = null
var fx := MapFX.new()
var _mats: Array = [] # every material that reads the hex textures
var _terrain_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _tree_mat: ShaderMaterial
var _mount_mat: ShaderMaterial
var _unit_mat: ShaderMaterial
var _ghost_mat: ShaderMaterial
var _plate_mat: ShaderMaterial
var _decal_mat: ShaderMaterial
var _shield_mat: ShaderMaterial
var _hex_img: Image = null
var _hex_tex: ImageTexture = null
var _zone_img: Image = null
var _zone_tex: ImageTexture = null
var _copies: Array = [] # Node3D per wrapped copy of the map
var _static: Array = [] # bushes and rocks of the current map
var _trees: Array = []
var _chunks: Array = [] # ground tiles
var _ground_near: PlaneMesh = null
var _ground_far: PlaneMesh = null
var _sun: DirectionalLight3D = null
var _env: Environment = null
var _lights: Array = []
var _models: Dictionary = {} # model id -> MultiMesh
var _decals: MultiMesh = null
var _plates: MultiMesh = null
var _shields: MultiMesh = null
var _flags: Dictionary = {} # nation -> {"nodes": [Node3D], "mat"}
var _missiles: Array = []
var _built_map := ""
var scale_k := 1.0
var _detail := true
var _px := -1.0
var _ui := -1.0
var _h := -1.0

# Hold 60 fps on any screen: when frames run long the scene is drawn at a lower
# resolution (the interface stays sharp), and it climbs back when there is room.
const SLOW_MS := 18.5
var _frame_ms := 16.0
var _wait := 3.0
var _raise_after := 8.0

func pace(delta: float) -> void:
	_frame_ms = lerpf(_frame_ms, clampf(delta * 1000.0, 1.0, 60.0), 0.05)
	_wait -= delta
	if _wait > 0.0:
		return
	if _frame_ms > SLOW_MS and scaling_3d_scale > 0.55:
		scaling_3d_scale = maxf(0.55, scaling_3d_scale - 0.12)
		_raise_after = minf(_raise_after * 1.6, 90.0) # it was too much: be slower to try again
		_wait = 1.2
	elif _frame_ms < 17.2 and scaling_3d_scale < 1.0:

		if _wait < -_raise_after:
			scaling_3d_scale = minf(1.0, scaling_3d_scale + 0.09)
			_wait = 1.2

func _init() -> void:
	name = "Scene3D"
	own_world_3d = true
	transparent_bg = false
	msaa_3d = Viewport.MSAA_2X
	screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	use_debanding = true
	anisotropic_filtering_level = Viewport.ANISOTROPY_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	handle_input_locally = false
	gui_disable_input = true

func _ready() -> void:
	_terrain_mat = _mat("terrain")
	_water_mat = _mat("water")
	_tree_mat = _mat("scenery")
	_mount_mat = _mat("scenery")
	_mount_mat.set_shader_parameter("is_mountain", true)
	_mats = [_terrain_mat, _water_mat, _tree_mat, _mount_mat]
	_unit_mat = _mat("unit")
	_ghost_mat = _mat("unit_ghost")
	_plate_mat = _mat("plate")
	_plate_mat.render_priority = 20
	_plate_mat.set_shader_parameter("digits", load("res://Assets/UI/map3d/digits.png"))
	_decal_mat = _mat("decal")
	_decal_mat.render_priority = 1
	_shield_mat = _mat("shield")
	_shield_mat.render_priority = 3
	var noise: Texture2D = load("res://Assets/UI/map3d/noise.png")
	for m in _mats:
		(m as ShaderMaterial).set_shader_parameter("noise_tex", noise)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(cam)
	cam.current = true
	_make_light()
	_decals = _multi(_quad_flat(), _decal_mat, true)
	_plates = _multi(_unit_quad(), _plate_mat, true)
	_shields = _multi(_dome(), _shield_mat, true)
	var puff_mat := _mat("puff")
	puff_mat.render_priority = 5
	puff_mat.set_shader_parameter("noise_tex", noise)
	var pi_node := MultiMeshInstance3D.new()
	pi_node.multimesh = fx.mm
	pi_node.material_override = puff_mat
	pi_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pi_node.custom_aabb = AABB(Vector3(-1000, -10, -1000), Vector3(2000, 60, 2000))
	add_child(pi_node)
	for i in range(4):
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.omni_attenuation = 1.4
		add_child(l)
		_lights.append(l)

func _mat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER_DIR + shader + ".gdshader")
	return m

func _make_light() -> void:
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-48.0, -52.0, 0.0) # late morning, from the upper left
	_sun.light_color = Color(1.0, 0.945, 0.84)
	_sun.light_energy = 1.6
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.2
	_sun.shadow_opacity = 0.86
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_blend_splits = true
	add_child(_sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.46, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.82, 0.92)
	sky_mat.ground_bottom_color = Color(0.20, 0.24, 0.28)
	sky_mat.ground_horizon_color = Color(0.62, 0.70, 0.78)
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.50
	_env.ambient_light_sky_contribution = 1.0
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.0 if RenderingServer.get_current_rendering_method() != "gl_compatibility" else 1.5 # (it comes out darker there)
	_env.tonemap_white = 6.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.02
	_env.glow_hdr_threshold = 1.15
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.10
	_env.adjustment_contrast = 1.07
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_env.ssao_enabled = true
		_env.ssao_radius = 0.7
		_env.ssao_intensity = 2.2
		_env.ssao_power = 1.6
		_env.ssao_light_affect = 0.15
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

# The light of the scene: "day" for play; the others for the menu and story pictures.
func set_mood(mood: String) -> void:
	var m: Dictionary = {
		"day": [Vector3(-48, -52, 0), Color(1.0, 0.945, 0.84), 1.6, 0.50, Color(0.25, 0.46, 0.78), Color(0.72, 0.82, 0.92), 0.0, Color(0.7, 0.8, 0.9)],
		"dawn": [Vector3(-17, -118, 0), Color(1.0, 0.70, 0.44), 2.0, 0.55, Color(0.22, 0.34, 0.62), Color(1.0, 0.72, 0.50), 0.010, Color(0.95, 0.70, 0.52)],
		"dusk": [Vector3(-15, 128, 0), Color(1.0, 0.56, 0.32), 2.1, 0.60, Color(0.20, 0.22, 0.46), Color(0.98, 0.52, 0.34), 0.010, Color(0.66, 0.40, 0.38)],
		"storm": [Vector3(-34, 150, 0), Color(0.70, 0.78, 0.90), 0.9, 0.55, Color(0.18, 0.22, 0.28), Color(0.42, 0.47, 0.54), 0.016, Color(0.36, 0.41, 0.48)],
		"night": [Vector3(-38, 140, 0), Color(0.56, 0.70, 1.0), 1.15, 0.75, Color(0.05, 0.085, 0.20), Color(0.16, 0.24, 0.44), 0.010, Color(0.09, 0.13, 0.25)],
		"ruin": [Vector3(-20, 120, 0), Color(1.0, 0.52, 0.30), 1.5, 0.75, Color(0.22, 0.14, 0.14), Color(0.56, 0.32, 0.24), 0.018, Color(0.34, 0.20, 0.16)],
	}
	var v: Array = m.get(mood, m["day"])
	_sun.rotation_degrees = v[0]
	_sun.light_color = v[1]
	_sun.light_energy = v[2]
	_env.ambient_light_energy = v[3]
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = v[4]
	sky.sky_horizon_color = v[5]
	sky.ground_horizon_color = v[5]
	sky.ground_bottom_color = (v[5] as Color).darkened(0.4)
	_env.fog_enabled = float(v[6]) > 0.0
	_env.fog_density = v[6]
	_env.fog_light_color = v[7]
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.3

static func _quad_flat() -> Mesh:
	var p := PlaneMesh.new()
	p.size = Vector2(2, 2)
	return p

static func _unit_quad() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	return q

static func _dome() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 1.0
	s.is_hemisphere = true
	s.radial_segments = 24
	s.rings = 10
	return s

# A MultiMesh drawn in every wrapped copy of the map.
func _multi(mesh: Mesh, mat: Material, flat: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true # (the Compatibility renderer misreads custom data without)
	mm.mesh = mesh
	mm.set_meta("mat", mat)
	mm.set_meta("flat", flat)
	for c in _copies:
		_show_multi(mm, c)
	return mm

func _show_multi(mm: MultiMesh, parent: Node3D) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mm.get_meta("mat")
	n.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(WorldMap.GRID_W * 1.7320508 + 7, 5, WorldMap.GRID_H * 1.5 + 7))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if bool(mm.get_meta("flat")) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(n)

static func center3(t: Vector2i, y: float = LAND_Y) -> Vector3:
	return Vector3((float(t.x) + 0.5 * float(t.y & 1)) * 1.7320508 + 0.8660254, y, float(t.y) * 1.5 + 1.0)

static func ground_y(t: Vector2i) -> float: # where a card on this hex stands
	return LAND_Y if WorldMap.is_land(t.x, t.y) else 0.02

# ------------------------------------------------------------------- map
# Lay out the current WorldMap: ground tiles, sea, trees, rocks, mountains.
func build_map() -> void:
	if _built_map == WorldMap.MAP_ID:
		return
	_built_map = WorldMap.MAP_ID
	for c in _copies:
		(c as Node3D).queue_free()
	_copies.clear()
	_chunks.clear()
	_static.clear()
	_trees.clear()
	_detail = true
	_px = -1.0 # (the new map needs its camera settings)
	var period := WorldMap.GRID_W * 1.7320508
	for k in ([-1, 0, 1] if WorldMap.WRAPS else [0]):
		var c := Node3D.new()
		c.position.x = k * period
		add_child(c)
		_copies.append(c)
	_hex_img = Image.create(WorldMap.GRID_W, WorldMap.GRID_H, false, Image.FORMAT_RGBA8)
	_zone_img = Image.create(WorldMap.GRID_W * ZONE_LAYERS, WorldMap.GRID_H, false, Image.FORMAT_RGBA8)
	_hex_tex = ImageTexture.create_from_image(_hex_img)
	_zone_tex = ImageTexture.create_from_image(_zone_img)
	for m in _mats:
		m.set_shader_parameter("hex_tex", _hex_tex)
		m.set_shader_parameter("zone_tex", _zone_tex)
		m.set_shader_parameter("grid", Vector2i(WorldMap.GRID_W, WorldMap.GRID_H))
		m.set_shader_parameter("wraps", WorldMap.WRAPS)
	_build_ground(period)
	_build_scenery()
	for mm in [_decals, _plates, _shields] + ([_bursts] if _bursts != null else []) + _models.values():
		for c in _copies:
			_show_multi(mm, c)
	for nm in _flags.keys():
		_flags[nm]["nodes"] = []

func _build_ground(period: float) -> void:
	var pad := 0.0 if WorldMap.WRAPS else 3.0
	var w := period + pad * 2.0 + (0.0 if WorldMap.WRAPS else 0.87)
	var h := WorldMap.GRID_H * 1.5 + 0.5 + 6.0
	var nx := maxi(1, roundi(w / 10.4))
	var nz := maxi(1, roundi(h / 10.4))
	var size := Vector2(w / nx, h / nz)
	_ground_near = PlaneMesh.new()
	_ground_near.size = size
	_ground_near.subdivide_width = 63
	_ground_near.subdivide_depth = 63
	_ground_far = PlaneMesh.new()
	_ground_far.size = size
	_ground_far.subdivide_width = 29
	_ground_far.subdivide_depth = 29
	for c in _copies:
		for j in range(nz):
			for i in range(nx):
				var n := MeshInstance3D.new()
				n.mesh = _ground_near
				n.material_override = _terrain_mat
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.position = Vector3(-pad + (i + 0.5) * size.x, 0.0, -3.0 + (j + 0.5) * size.y)
				n.custom_aabb = AABB(Vector3(-size.x * 0.5, -0.7, -size.y * 0.5), Vector3(size.x, 1.6, size.y))
				c.add_child(n)
				_chunks.append(n)
	var old := get_node_or_null("Sea")
	if old != null:
		remove_child(old)
		old.queue_free()
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(period * 3.0 + 500.0, WorldMap.GRID_H * 1.5 + 500.0)
	sea.mesh = pm
	sea.material_override = _water_mat
	sea.position = Vector3(period * 0.5, 0.0, WorldMap.GRID_H * 0.75)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

# Trees and rocks by terrain, in tiles of the map so those out of sight are culled.
func _build_scenery() -> void:
	const TILE := 10
	var r := RandomNumberGenerator.new()
	for ty in range(0, WorldMap.GRID_H, TILE):
		for tx in range(0, WorldMap.GRID_W, TILE):
			var lots: Dictionary = {} # mesh id -> [[Transform3D, Color], ...]
			for y in range(ty, mini(ty + TILE, WorldMap.GRID_H)):
				for x in range(tx, mini(tx + TILE, WorldMap.GRID_W)):
					if not WorldMap.is_land(x, y):
						continue
					r.seed = x * 73856093 ^ y * 19349663
					_plant(lots, Vector2i(x, y), r)
			for id in lots.keys():
				_place_lot(id, lots[id])

func _plant(lots: Dictionary, t: Vector2i, r: RandomNumberGenerator) -> void:
	var lat := 0.0 if WorldMap.GRID_H == 0 else lerpf(WorldMap.LAT_TOP, WorldMap.LAT_BOT, float(t.y) / WorldMap.GRID_H)
	var cold := absf(lat) > 53.0
	var c := center3(t)
	var put := func(id: String, p: Vector2, k: float, up: float = 0.0) -> void:
		# whatever would stand in front of (or in) a card steps aside when one is there
		var mid := 1.0 if (p.length() < 0.60 or (p.y > 0.12 and absf(p.x) < 0.66)) else 0.0
		var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k, k * r.randf_range(0.88, 1.15), k))
		if not lots.has(id):
			lots[id] = []
		(lots[id] as Array).append([Transform3D(b, c + Vector3(p.x, up, p.y)), Color(r.randf(), mid, r.randf(), 0.0)])
	var spot := func(lo: float, hi: float) -> Vector2:
		var a := r.randf() * TAU
		return Vector2(cos(a), sin(a)) * sqrt(r.randf_range(lo * lo, hi * hi))
	match WorldMap.terrain_at(t.x, t.y):
		WorldMap.JUNGLE:
			var tropic := absf(lat) < 24.0
			for i in range(17):
				var p: Vector2 = spot.call(0.0, 0.90)
				var id := ("pine%d" % (r.randi() % 1)) if cold else ("broadleaf%d" % (r.randi() % 3))
				if tropic and r.randf() < 0.28:
					id = "palm0"
				elif not cold and not tropic and r.randf() < 0.25:
					id = "pine0"
				put.call(id, p, r.randf_range(1.0, 1.5), 0.02)
		WorldMap.GRASSLAND:
			for i in range(r.randi_range(0, 3)):
				put.call("pine0" if cold else "broadleaf%d" % (r.randi() % 3), spot.call(0.55, 0.88), r.randf_range(0.75, 1.1))
			for i in range(r.randi_range(0, 2)):
				put.call("bush%d" % (r.randi() % 2), spot.call(0.35, 0.85), r.randf_range(0.8, 1.2))
			if r.randf() < 0.18:
				put.call("rock%d" % (r.randi() % 2), spot.call(0.5, 0.85), r.randf_range(0.8, 1.4))
		WorldMap.DESERT:
			if r.randf() < 0.30:
				put.call("cactus0", spot.call(0.5, 0.85), r.randf_range(0.8, 1.2))
			if r.randf() < 0.35:
				put.call("rock%d" % (r.randi() % 2), spot.call(0.4, 0.85), r.randf_range(0.8, 1.7))
			if r.randf() < 0.07:
				for i in range(4):
					put.call("palm0", spot.call(0.5, 0.8), r.randf_range(0.9, 1.2))
		WorldMap.SNOW:
			for i in range(r.randi_range(0, 4)):
				put.call("snowpine0", spot.call(0.45, 0.88), r.randf_range(0.8, 1.25))
			if r.randf() < 0.20:
				put.call("icerock0", spot.call(0.45, 0.85), r.randf_range(0.8, 1.5))
		WorldMap.MOUNTAIN:
			var id := "mountain%d" % (r.randi() % 5)
			if not lots.has(id):
				lots[id] = []
			var k := r.randf_range(0.92, 1.08)
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k, r.randf_range(0.85, 1.12), k))
			var o := Vector3(r.randf_range(-0.13, 0.13), 0.0, r.randf_range(-0.16, 0.08))
			(lots[id] as Array).append([Transform3D(b, c + o), Color(r.randf(), 0.0, r.randf(), 0.0)])

func _place_lot(id: String, lot: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = SceneryModels.mesh_for(id)
	mm.instance_count = lot.size()
	for i in range(lot.size()):
		mm.set_instance_transform(i, lot[i][0])
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, lot[i][1])
	var small := id.begins_with("bush") or id.begins_with("rock") or id.begins_with("icerock")
	for c in _copies:
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = _mount_mat if id.begins_with("mountain") else _tree_mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if small:
			_static.append(n) # too small to see from afar
		elif not id.begins_with("mountain"):
			_trees.append(n)
			n.set_meta("id", id)
		c.add_child(n)

# ------------------------------------------------------------- hex textures
# owners: "x,y" -> nation; ids: nation -> 1-based index into the colours; occupied and
# scars: "x,y" -> ...
func set_hexes(owners: Dictionary, ids: Dictionary, occupied: Dictionary, scars: Dictionary) -> void:
	var w := WorldMap.GRID_W
	var data := PackedByteArray()
	data.resize(w * WorldMap.GRID_H * 4)
	var o := 0
	for y in range(WorldMap.GRID_H):
		var row: String = WorldMap.ROWS[y]
		for x in range(w):
			var k := "%d,%d" % [x, y]
			data[o] = TERRAIN_CODE.get(row[x], 0)
			data[o + 1] = int(ids.get(owners.get(k, ""), 0))
			var bits := 1 if occupied.has(k) else 0
			if WorldMap.is_void(x, y):
				bits |= 2
			if scars.has(k):
				bits |= 8 if scars[k] == "wasteland" else 4
			data[o + 2] = bits
			data[o + 3] = 255
			o += 4
	_hex_img.set_data(w, WorldMap.GRID_H, false, Image.FORMAT_RGBA8, data)
	_hex_tex.update(_hex_img)

const TERRAIN_CODE := {".": 0, "g": 1, "d": 2, "m": 3, "s": 4, "j": 5}

func set_nation_colors(cols: Array, player_id: int) -> void: # sRGB, index = id - 1
	var packed: Array = []
	for i in range(12):
		packed.append(cols[i] if i < cols.size() else Color.WHITE)
	for m in _mats:
		m.set_shader_parameter("nation_col", PackedColorArray(packed))
		m.set_shader_parameter("player_id", float(player_id))

# zones: up to 3 {hexes, color}; placeable: "x,y" -> true
func set_zones(zones: Array, placeable: Dictionary, place_col: Color) -> void:
	_zone_img.fill(Color(0, 0, 0, 0))
	for z in range(mini(zones.size(), ZONE_LAYERS - 1)):
		var col: Color = zones[z]["color"]
		col.a = 1.0
		for h in (zones[z]["hexes"] as Dictionary).keys():
			if WorldMap.in_bounds(h.x, h.y):
				_zone_img.set_pixel(h.x + z * WorldMap.GRID_W, h.y, col)
	place_col.a = 1.0
	for k in placeable.keys():
		var h := MapWar.key_to_hex(str(k))
		if WorldMap.in_bounds(h.x, h.y):
			_zone_img.set_pixel(h.x + (ZONE_LAYERS - 1) * WorldMap.GRID_W, h.y, place_col)
	_zone_tex.update(_zone_img)
	var on := (1 << mini(zones.size(), ZONE_LAYERS - 1)) - 1
	if not placeable.is_empty():
		on |= 1 << (ZONE_LAYERS - 1)
	for m in _mats:
		m.set_shader_parameter("zones_on", on)

func set_marks(hover: Vector2i, sel: Vector2i) -> void:
	for m in [_terrain_mat, _water_mat]:
		m.set_shader_parameter("hover_hex", Vector2(hover))
		m.set_shader_parameter("sel_hex", Vector2(sel))

# ----------------------------------------------------------------- camera
# px: hex size in pixels at the focus; h: view height in the same pixels; ui: physical
# pixels per design pixel.
func set_view(cam_xf: Transform3D, dist: float, px: float, h: float, ui: float) -> void:
	cam.transform = cam_xf
	cam.near = maxf(0.1, dist * 0.2)
	cam.far = dist * 4.0 + 60.0
	if is_equal_approx(px, _px) and is_equal_approx(ui, _ui) and is_equal_approx(h, _h):
		return # only moved: nothing below depends on where
	_px = px
	_ui = ui
	_h = h
	_sun.directional_shadow_max_distance = dist * 1.9 + 4.0
	_sun.directional_shadow_split_1 = 0.45
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if px < 26.0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	set_lite(px < LITE_PX)
	_env.ssao_enabled = px > 15.0 and RenderingServer.get_current_rendering_method() == "forward_plus" # (too fine to see from afar)
	var far_v := 1.0 - smoothstep(11.0, 30.0, px)
	scale_k = lerpf(1.12, 1.75, 1.0 - smoothstep(9.0, 26.0, px))
	for m in _mats:
		m.set_shader_parameter("far_view", far_v)
		m.set_shader_parameter("line_w", clampf(1.7 / px, 0.035, 0.17))
		m.set_shader_parameter("grid_alpha", lerpf(0.20, 0.07, far_v))
	for m in [_unit_mat, _ghost_mat, _plate_mat, _decal_mat]:
		m.set_shader_parameter("scale_k", scale_k)
	_plate_mat.set_shader_parameter("px_unit", 2.0 * tan(deg_to_rad(FOV) * 0.5) / (h * ui))
	_plate_mat.set_shader_parameter("ui", ui * clampf(px / 34.0, 0.80, 1.35))
	_plate_mat.set_shader_parameter("detail", 1.0 if px >= 22.0 else 0.0)
	for nm in _flags.keys():
		(_flags[nm]["mat"] as ShaderMaterial).set_shader_parameter("scale_k", scale_k * 1.12)
	var gm := _ground_near if px > 20.0 else _ground_far
	if not _chunks.is_empty() and (_chunks[0] as MeshInstance3D).mesh != gm:
		for c in _chunks:
			c.mesh = gm
	if (px > 17.0) != _detail:
		_detail = px > 17.0
		for n in _static:
			n.visible = _detail
		for n in _trees:
			(n.multimesh as MultiMesh).mesh = SceneryModels.mesh_for(n.get_meta("id"), not _detail)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _detail else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ cards
# Transform rows of one MultiMesh instance.
static func _row(buf: PackedFloat32Array, x: Transform3D) -> void:
	buf.append_array([x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z])

static func _fill(mm: MultiMesh, buf: PackedFloat32Array, stride: int) -> void:
	var n := buf.size() / stride
	if mm.instance_count != n:
		mm.instance_count = n
	if n > 0:
		mm.buffer = buf

func model_multi(id: String) -> MultiMesh:
	if not _models.has(id):
		_models[id] = _multi(UnitModels.mesh_for(id, _lite), _unit_mat, false)
	return _models[id]

var _lite := false
# Zoomed out, every card is on screen at once and small: draw the light models.
func set_lite(on: bool) -> void:
	if on == _lite:
		return
	_lite = on
	for id in _models.keys():
		(_models[id] as MultiMesh).mesh = UnitModels.mesh_for(id, on)

# lots: model id -> [[Transform3D, nation colour (linear), phase + 1 if a wreck], ...]
func set_models(lots: Dictionary) -> void:
	for id in _models.keys():
		if not lots.has(id) and (_models[id] as MultiMesh).instance_count > 0:
			(_models[id] as MultiMesh).instance_count = 0
	for id in lots.keys():
		var buf := PackedFloat32Array()
		for it in lots[id]:
			_row(buf, it[0])
			var c: Color = it[1]
			buf.append_array([1.0, 1.0, 1.0, 1.0, c.r, c.g, c.b, it[2]])
		_fill(model_multi(id), buf, 20)

# rows: [[position, height, nation colour, hp, attack (-1 none, +1000 x4), share left, flags], ...]
func set_plates(rows: Array) -> void:
	var buf := PackedFloat32Array()
	for r in rows:
		var p: Vector3 = r[0]
		var c: Color = r[2]
		buf.append_array([1.0, 0.0, 0.0, p.x, 0.0, r[1], 0.0, p.y, 0.0, 0.0, 1.0, p.z, c.r, c.g, c.b, 1.0, r[3], r[4], r[5], r[6]])
	_fill(_plates, buf, 20)

# rows: [[position, radius, colour, kind, param], ...] (kinds: decal.gdshader)
func set_decals(rows: Array) -> void:
	_fill(_decals, _decal_rows(rows), 20)

static func _decal_rows(rows: Array) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	for r in rows:
		var p: Vector3 = r[0]
		var c: Color = r[2]
		var s: float = r[1]
		buf.append_array([s, 0.0, 0.0, p.x, 0.0, s, 0.0, p.y, 0.0, 0.0, s, p.z, c.r, c.g, c.b, c.a, r[3], r[4], 0.0, 0.0])
	return buf

func move_decal(i: int, p: Vector3, s: float) -> void:
	_decals.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), p))

func move_plate(i: int, p: Vector3, h: float) -> void:
	_plates.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.0, h, 1.0)), p))

# Short-lived rings, apart from the standing marks so those needn't be rewritten.
var _bursts: MultiMesh = null
func set_bursts(rows: Array) -> void:
	if _bursts == null:
		if rows.is_empty():
			return
		_bursts = _multi(_quad_flat(), _decal_mat, true)
	if rows.is_empty() and _bursts.instance_count == 0:
		return
	_fill(_bursts, _decal_rows(rows), 20)

func set_shields(rows: Array) -> void: # [[position, radius, colour, phase], ...]
	var buf := PackedFloat32Array()
	for r in rows:
		var p: Vector3 = r[0]
		var c: Color = r[2]
		var s: float = r[1]
		buf.append_array([s, 0.0, 0.0, p.x, 0.0, s, 0.0, p.y, 0.0, 0.0, s, p.z, c.r, c.g, c.b, c.a, r[3], 0.0, 0.0, 0.0])
	_fill(_shields, buf, 20)

# ------------------------------------------------------------------ flags
# sites: nation -> [hex, cloth texture, nation colour (linear)] of every living nation
func set_flags(sites: Dictionary) -> void:
	for nm in _flags.keys():
		if not sites.has(nm):
			for n in _flags[nm]["nodes"]:
				(n as Node3D).visible = false
	for nm in sites.keys():
		if not _flags.has(nm):
			var mat := _mat("flag")
			mat.set_shader_parameter("cloth", sites[nm][1])
			mat.set_shader_parameter("phase", float(nm.hash() % 100) * 0.07)
			_flags[nm] = {"mat": mat, "nodes": []}
		var f: Dictionary = _flags[nm]
		if (f["nodes"] as Array).is_empty():
			for c in _copies:
				var cloth := MeshInstance3D.new()
				var q := PlaneMesh.new()
				q.orientation = PlaneMesh.FACE_Z
				q.size = Vector2(0.98, 0.62)
				q.center_offset = Vector3(0.51, 1.36, 0.0)
				q.subdivide_width = 18
				q.subdivide_depth = 5
				cloth.mesh = q
				cloth.material_override = f["mat"]
				cloth.extra_cull_margin = 1.0
				c.add_child(cloth)
				f["nodes"].append(cloth)
		for n in f["nodes"]:
			(n as Node3D).visible = true
			(n as Node3D).position = center3(sites[nm][0])
		(f["mat"] as ShaderMaterial).set_shader_parameter("scale_k", scale_k * 1.12)

# --------------------------------------------------------------- effects
func place_lights() -> void:
	var want: Array = fx.lights
	want.sort_custom(func(a, b): return a[2] > b[2])
	for i in range(_lights.size()):
		var l: OmniLight3D = _lights[i]
		l.visible = i < want.size()
		if l.visible:
			l.position = want[i][0]
			l.light_color = want[i][1]
			l.light_energy = want[i][2]
			l.omni_range = want[i][3]

# flying things this frame: [[model id, Transform3D], ...]
func set_flying(rows: Array) -> void:
	while _missiles.size() < rows.size():
		var n := MeshInstance3D.new()
		n.material_override = _unit_mat # (no INSTANCE_CUSTOM: it reads as zero)
		add_child(n)
		_missiles.append(n)
	for i in range(_missiles.size()):
		var n: MeshInstance3D = _missiles[i]
		n.visible = i < rows.size()
		if n.visible:
			n.mesh = UnitModels.mesh_for(rows[i][0])
			n.transform = rows[i][1]

var _ghost: MeshInstance3D = null
func set_ghost(card_name: String, p: Vector3, yaw: float, nation: Color) -> void:
	if card_name == "":
		if _ghost != null:
			_ghost.visible = false
		return
	if _ghost == null:
		_ghost = MeshInstance3D.new()
		_ghost.material_override = _ghost_mat
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ghost)
	_ghost.visible = true
	_ghost_mat.set_shader_parameter("ghost_col", Vector3(nation.r, nation.g, nation.b))
	_ghost.mesh = UnitModels.mesh_for(card_name)
	_ghost.transform = Transform3D(Basis(Vector3.UP, yaw), p)
