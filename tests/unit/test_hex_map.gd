extends GutTest
# GUT suite for the hex world map: odd-r hex adjacency and pixel <-> hex picking.

func test_hex_neighbors_symmetric():
	for y in range(WorldMap.GRID_H):
		for x in range(WorldMap.GRID_W):
			var t := Vector2i(x, y)
			var nbs: Array = MapCampaign.wrapped_neighbors(t)
			assert_true(nbs.size() <= 6, "at most 6 neighbors")
			if y > 0 and y < WorldMap.GRID_H - 1:
				assert_eq(nbs.size(), 6, "interior hex has 6 neighbors")
			for n in nbs:
				assert_true(MapCampaign.wrapped_neighbors(n as Vector2i).has(t), "adjacency symmetric %s/%s" % [t, n])

func test_hex_edge_index_points_back():
	# Edge i of a hex and edge (i+3)%6 of its neighbor are the same shared edge.
	for t in [Vector2i(10, 4), Vector2i(10, 5), Vector2i(0, 7), Vector2i(WorldMap.GRID_W - 1, 8)]:
		for i in range(6):
			var n := MapCampaign.hex_neighbor(t, i)
			assert_eq(MapCampaign.hex_neighbor(n, (i + 3) % 6), t, "edge %d of %s mirrors back" % [i, t])

func test_pixel_to_hex_roundtrip():
	var view := WorldMapView.new()
	view.size = Vector2(1500, 900)
	add_child_autofree(view)
	view.size = Vector2(1500, 900)
	view.center_on(Vector2i(WorldMap.GRID_W / 2, WorldMap.GRID_H / 2), 1.5)
	var m: Array = view.metrics()
	var seen := 0
	for y in range(WorldMap.GRID_H):
		for x in range(WorldMap.GRID_W):
			var c: Vector2 = view.hex_center(x, y, m)
			if c.x < 0 or c.y < 0 or c.x > view.size.x or c.y > view.size.y:
				continue # the tilted camera doesn't show every hex
			seen += 1
			assert_eq(view.tile_at_point(c), Vector2i(x, y), "centre of (%d,%d) picks itself" % [x, y])
	assert_gt(seen, 100, "most of the map is on screen")
	assert_eq(view.tile_at_point(Vector2(-50, -50)), Vector2i(-1, -1), "outside map picks nothing")

func test_picking_after_zoom_pan_and_wrap():
	var view := WorldMapView.new()
	add_child_autofree(view)
	view.size = Vector2(1400, 800)
	view.center_on(Vector2i(2, 10), 2.5) # near the seam: the view shows both ends of the world
	view.pan_by(Vector2(333, -41))
	var m: Array = view.metrics()
	var last := WorldMap.GRID_W - 1
	for t in [Vector2i(0, 10), Vector2i(last, 10), Vector2i(3, 11), Vector2i(last - 1, 9)]:
		var p: Vector2 = view.screen_pos(t, m)
		if p.x > 0 and p.x < view.size.x and p.y > 0 and p.y < view.size.y:
			assert_eq(view.tile_at_point(p), t, "wrapped copy of %s picks itself" % t)
	view.zoom_by(10.0)
	assert_eq(view.zoom, WorldMapView.ZOOM_MAX, "zoom clamps at max")
	view.zoom_by(0.001)
	assert_eq(view.zoom, WorldMapView.ZOOM_MIN, "zoom clamps at min")
