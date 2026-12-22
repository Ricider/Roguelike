extends GutTest
# Hospitals (MapWar.hospital_heal). Synthetic territory on row 10 as in
# test_map_war.gd: A owns 10-14, B 15-25, C 26-30; flags at 12, 20 and 28.

const A := "Horde"
const B := "Coalition Army"

func _plain_player(_nm: String) -> Player:
	return Player.new(100, 200, 200)

func _war() -> MapWar:
	var c := MapCampaign.new(A)
	var w := MapWar.new()
	w.setup(c, _plain_player, Player.new(100, 200, 200))
	for k in w.units.keys().duplicate():
		w._remove(k)
	var owner := {}
	for x in range(10, 15):
		owner[MapCampaign.key_of(x, 10)] = A
	for x in range(15, 26):
		owner[MapCampaign.key_of(x, 10)] = B
	for x in range(26, 31):
		owner[MapCampaign.key_of(x, 10)] = "Insurgents"
	c.owner = owner
	w.rng.seed = 1234
	return w

# A unit of `nation` at x on row 10, `hurt` HP below its maximum.
func _hurt_unit(w: MapWar, nation: String, x: int, hurt: int, card: Unit = null) -> Unit:
	var u: Unit = card if card != null else Tank.new()
	w._put(nation, u, Vector2i(x, 10))
	u.HitPoints -= hurt
	return u

func test_hospital_stats():
	var h := Hospital.new()
	assert_eq([h.HitPoints, h.Income, h.MoneyCost, h.BioCost, h.InfluenceCost], [25, 0, 25, 30, 30])
	assert_true(h is Building)

func test_heals_own_units_within_two_hexes():
	var w := _war()
	w._put(B, Hospital.new(), Vector2i(18, 10))
	var near := _hurt_unit(w, B, 16, 5) # 2 away
	var far := _hurt_unit(w, B, 21, 5) # 3 away
	var enemy := _hurt_unit(w, A, 19, 5) # in range, but not B's
	var near0 := near.HitPoints
	var healed := w.hospital_heal(B)
	assert_eq(near.HitPoints, near0 + MapWar.HOSPITAL_HEAL, "2 hexes away: +3")
	assert_eq(far.HitPoints, Tank.new().HitPoints - 5, "3 hexes away: nothing")
	assert_eq(enemy.HitPoints, Tank.new().HitPoints - 5, "enemy units aren't healed")
	assert_eq(healed, [[Vector2i(16, 10), 3]], "reported for the screen")

func test_never_above_max_and_no_stacking():
	var w := _war()
	w._put(B, Hospital.new(), Vector2i(17, 10))
	w._put(B, Hospital.new(), Vector2i(19, 10)) # both reach 18
	var scratched := _hurt_unit(w, B, 18, 1)
	var hurt := _hurt_unit(w, B, 16, 8)
	var full := _hurt_unit(w, B, 15, 0)
	var hurt0 := hurt.HitPoints
	w.hospital_heal(B)
	assert_eq(scratched.HitPoints, Tank.new().HitPoints, "1 HP short: healed to full, not beyond")
	assert_eq(hurt.HitPoints, hurt0 + 3, "two Hospitals in reach still heal 3 once")
	assert_eq(full.HitPoints, Tank.new().HitPoints, "a full unit stays full")

func test_buildings_are_not_repaired_and_dead_hospitals_do_nothing():
	var w := _war()
	var hosp := Hospital.new()
	w._put(B, hosp, Vector2i(18, 10))
	var wall := Wall.new()
	w._put(B, wall, Vector2i(17, 10))
	wall.HitPoints -= 5
	hosp.HitPoints -= 5
	w.hospital_heal(B)
	assert_eq(wall.HitPoints, 15, "walls aren't repaired")
	assert_eq(hosp.HitPoints, 20, "nor the Hospital itself")
	var u := _hurt_unit(w, B, 16, 5)
	hosp.HitPoints = 0
	w.hospital_heal(B)
	assert_eq(u.HitPoints, Tank.new().HitPoints - 5, "a Hospital at 0 HP heals nobody")

func test_begin_turn_heals_after_fallout():
	var w := _war()
	w._put(B, Hospital.new(), Vector2i(18, 10))
	var u := _hurt_unit(w, B, 17, 6)
	w.scars[MapCampaign.key_of(17, 10)] = "wasteland"
	var weak := _hurt_unit(w, B, 16, 0, Infantry.new())
	weak.HitPoints = 2
	w.scars[MapCampaign.key_of(16, 10)] = "wasteland"
	var hp0 := u.HitPoints
	w.begin_turn(B)
	assert_eq(u.HitPoints, hp0 - MapWar.FALLOUT_DAMAGE + MapWar.HOSPITAL_HEAL, "fallout, then the Hospital")
	assert_false(w.units.has(MapCampaign.key_of(16, 10)), "killed by fallout first: no healing brings it back")
	assert_eq(w.last_healed.size(), 1)
	w.begin_turn(A)
	assert_eq(w.last_healed, [], "only on its own nation's turn")

func test_starting_decks():
	var want := {"Peace Keepers": 2, "State Troops": 1, "Coalition Army": 1, "Horde": 0}
	var gs = load("res://GodotHelpers/GameState.gd").new()
	for nm in want.keys():
		var p: Player = gs.make_player_by_name(nm)
		var n := 0
		for c in p.DrawPile + p.DiscardPile + p.Hand + p.get_all_board_cards():
			if c is Hospital:
				n += 1
		assert_eq(n, want[nm], "%s starts with %d" % [nm, want[nm]])
	assert_true(gs.make_player_by_name("Peace Keepers")._base_card_by_name("Hospital") is Hospital, "known by name (saves, shop)")
	gs.free()

func test_ai_builds_hospitals_and_brings_the_wounded():
	var w := _war()
	var p: Player = w.players[B]
	p.MoneySupply = 200
	p.BioSupply = 200
	var hosp := Hospital.new()
	p.Hand = [hosp]
	var placed := w.ai_build(B)
	assert_eq(placed.size(), 1, "the AI builds it")
	assert_eq(w.campaign.owner_of(placed[0][1].x, placed[0][1].y), B, "on its own land")
	# a hurt unit values hexes in Hospital range more than a healthy one does
	var hh: Vector2i = placed[0][1]
	var k := MapCampaign.key_of(hh.x + 3, 10)
	var u := Tank.new()
	w._put(B, u, Vector2i(hh.x + 3, 10))
	var wts := w._move_weights(B)
	var in_range := Vector2i(hh.x + 2, 10)
	var out_range := Vector2i(hh.x + 3, 10)
	var gain_full := w._position_score(B, k, in_range, [], [], 4, wts) - w._position_score(B, k, out_range, [], [], 4, wts)
	u.HitPoints = u.HitPoints / 2
	var gain_hurt := w._position_score(B, k, in_range, [], [], 4, wts) - w._position_score(B, k, out_range, [], [], 4, wts)
	var hurt_frac := 1.0 - float(u.HitPoints) / float(Tank.new().HitPoints)
	assert_almost_eq(gain_hurt - gain_full, float(MapWar.AI_DEFAULT["w_hospital"]) * hurt_frac, 0.01, "about half its HP gone: w_hospital x that share more")
