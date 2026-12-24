# MissionHud: a story mission's objective tracker (top left of the map) and its
# radio (bottom right): portraits of the campaign's cast talking to the player while
# the war goes on. The map screen owns it and calls sync() whenever the war changed.
extends Control
class_name MissionHud

const GOLD := Color(1.0, 0.84, 0.35)
const HOLD := 3.2          # seconds a finished radio line stays up, plus...
const HOLD_PER_CHAR := 0.03
const TYPE_SPEED := 0.018

signal drained

var _box: PanelContainer = null
var _list: VBoxContainer = null
var _sig: String = ""
var _open: bool = true
var _head: Button = null

var _radio: PanelContainer = null
var _face: TextureRect = null
var _who: Label = null
var _line: RichTextLabel = null
var _more: Label = null
var _queue: Array = []
var _typing: Tween = null
var _shown_for: float = 0.0
var _talking: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_box = PanelContainer.new()
	_box.name = "Objectives"
	_box.add_theme_stylebox_override("panel", _slab(Color(1.0, 0.84, 0.35, 0.5)))
	_box.position = Vector2(10, 10)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(v)
	_head = Button.new()
	_head.name = "ObjectivesToggle"
	_head.flat = true
	_head.focus_mode = Control.FOCUS_NONE
	_head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_head.add_theme_font_size_override("font_size", 17)
	_head.add_theme_color_override("font_color", GOLD)
	_head.pressed.connect(func():
		_open = not _open
		_sig = ""
		_rebuild(_last_mission))
	v.add_child(_head)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_list)
	_radio = PanelContainer.new()
	_radio.name = "Radio"
	_radio.add_theme_stylebox_override("panel", _slab(Color(0.45, 0.9, 1.0, 0.7)))
	_radio.anchor_left = 1.0
	_radio.anchor_right = 1.0
	_radio.anchor_top = 1.0
	_radio.anchor_bottom = 1.0
	_radio.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_radio.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_radio.offset_right = -10
	_radio.offset_bottom = -10
	_radio.visible = false
	_radio.mouse_filter = Control.MOUSE_FILTER_STOP
	_radio.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_radio.accept_event()
			skip())
	add_child(_radio)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.add_child(row)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(96, 96)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_face)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_who = Label.new()
	_who.add_theme_font_size_override("font_size", 16)
	_who.add_theme_color_override("font_color", GOLD)
	col.add_child(_who)
	_line = RichTextLabel.new()
	_line.bbcode_enabled = true
	_line.fit_content = true
	_line.scroll_active = false
	_line.custom_minimum_size = Vector2(470, 52)
	_line.add_theme_font_size_override("normal_font_size", 18)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_line)
	_more = Label.new()
	_more.add_theme_font_size_override("font_size", 13)
	_more.add_theme_color_override("font_color", Color(0.65, 0.68, 0.8))
	col.add_child(_more)

static func _slab(edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.09, 0.86)
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	return sb

# --------------------------------------------------------------- objectives
var _last_mission: StoryMission = null

func sync(m: StoryMission) -> void:
	_last_mission = m
	_rebuild(m)

# [[state, text, status], ...]: state is "todo", "done", "guard", "bonus", "bonus_done" or "lost"
static func rows_for(m: StoryMission) -> Array:
	var rows: Array = []
	for o in m.objectives():
		var pr := m.progress(o)
		var status := ""
		if m.is_done(o):
			rows.append(["done", str(o["text"]), ""])
			continue
		match str(o["type"]):
			"survive":
				status = "round %d of %d" % [mini(m.war.turn, int(o["n"])), int(o["n"])]
			"conquer":
				status = ""
			_:
				if int(pr[1]) > 1:
					status = "%d of %d" % [int(pr[0]), int(pr[1])]
		rows.append(["todo", str(o["text"]), status])
	for f in m.fails():
		var st := m.fail_state(f)
		rows.append(["lost" if bool(st[0]) else "guard", str(f["rule"]), str(st[1])])
	for b in m.bonuses():
		var txt := "Bonus: %s" % str(b["text"])
		if m.is_done(b):
			rows.append(["bonus_done", txt, ""])
		elif m.failed_bonus.has(str(b["id"])):
			rows.append(["lost", txt, "missed"])
		else:
			var parts: Array = []
			if not str(b["type"]) in ["keepsafe", "intact"]:
				var pb := m.progress(b)
				if int(pb[1]) > 1:
					parts.append("%d of %d" % [int(pb[0]), int(pb[1])])
			if b.has("by"):
				parts.append("by round %d" % int(b["by"]))
			rows.append(["bonus", txt, ", ".join(parts)])
	return rows

const LOOK := {
	"todo": [Color(1, 1, 1), Color(1.0, 0.84, 0.35)],
	"done": [Color(0.6, 0.95, 0.6), Color(0.35, 0.9, 0.4)],
	"guard": [Color(1.0, 0.78, 0.7), Color(1.0, 0.45, 0.35)],
	"bonus": [Color(0.75, 0.9, 1.0), Color(0.45, 0.8, 1.0)],
	"bonus_done": [Color(0.6, 0.95, 0.6), Color(0.35, 0.9, 0.4)],
	"lost": [Color(0.6, 0.6, 0.66), Color(0.5, 0.35, 0.35)],
}

func _rebuild(m: StoryMission) -> void:
	_box.visible = m != null
	if m == null:
		return
	var rows := rows_for(m)
	var sig := str(rows) + str(_open)
	if sig == _sig:
		return
	_sig = sig
	_head.text = "OBJECTIVES" if _open else "OBJECTIVES (click to show)"
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_list.visible = _open
	if _open:
		for r in rows:
			_list.add_child(_row(r))
	_box.reset_size()

func _row(r: Array) -> Control:
	var look: Array = LOOK[r[0]]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tick := Control.new()
	tick.custom_minimum_size = Vector2(16, 22)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var state: String = r[0]
	tick.draw.connect(func():
		var c: Color = look[1]
		tick.draw_rect(Rect2(1, 4, 14, 14), c, state in ["done", "bonus_done"], -1.0 if state in ["done", "bonus_done"] else 2.0)
		if state in ["done", "bonus_done"]:
			tick.draw_polyline(PackedVector2Array([Vector2(4, 11), Vector2(7, 14), Vector2(12, 7)]), Color(0.03, 0.1, 0.04), 2.5)
		elif state == "lost":
			tick.draw_line(Vector2(4, 7), Vector2(12, 15), c, 2.0)
			tick.draw_line(Vector2(12, 7), Vector2(4, 15), c, 2.0)
		elif state == "guard":
			tick.draw_rect(Rect2(6, 6, 4, 6), c)
			tick.draw_rect(Rect2(6, 13, 4, 3), c))
	row.add_child(tick)
	var l := Label.new()
	l.text = str(r[1]) + ("  (%s)" % str(r[2]) if str(r[2]) != "" else "")
	l.custom_minimum_size = Vector2(330, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", look[0])
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return row

# -------------------------------------------------------------------- radio
func say(lines: Array) -> void:
	_queue.append_array(lines)
	if not _talking and not _queue.is_empty():
		_next()

func is_talking() -> bool:
	return _talking

func clear() -> void:
	_queue.clear()
	if _typing != null and _typing.is_valid():
		_typing.kill()
	_talking = false
	_radio.visible = false
	_sig = ""

func _next() -> void:
	if _queue.is_empty():
		_talking = false
		_radio.visible = false
		drained.emit()
		return
	_talking = true
	var pair: Array = _queue.pop_front()
	var who: Dictionary = StoryText.cast(str(pair[0]))
	_face.texture = StoryText.portrait(str(pair[0]))
	_who.text = str(who.get("name", pair[0])).to_upper()
	_line.text = str(pair[1])
	_more.text = "Click for the next message" if not _queue.is_empty() else "Click to close"
	_radio.visible = true
	_radio.reset_size()
	_shown_for = 0.0
	_line.visible_ratio = 0.0
	if _typing != null and _typing.is_valid():
		_typing.kill()
	_typing = create_tween()
	_typing.tween_property(_line, "visible_ratio", 1.0, maxf(0.2, str(pair[1]).length() * TYPE_SPEED))
	var sm = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play("card_select", -8.0)

# A click: show the whole line at once, or go on to the next.
func skip() -> void:
	if _typing != null and _typing.is_valid() and _typing.is_running():
		_typing.kill()
		_line.visible_ratio = 1.0
		_shown_for = 0.0
		return
	_next()

func _process(delta: float) -> void:
	if not _talking or (_typing != null and _typing.is_valid() and _typing.is_running()):
		return
	_shown_for += delta
	if _shown_for > HOLD + _line.get_parsed_text().length() * HOLD_PER_CHAR:
		_next()
