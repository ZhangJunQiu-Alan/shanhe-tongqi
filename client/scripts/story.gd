class_name Story extends Control
## 剧情对白：章节画为景，说话人立绘半身入画，逐字显现，点按推进。

signal done
var lines := []
var scene := ""
var boss := ""
var heading := ""
var _at := -1
var _text: Label
var _name: Label
var _face: TextureRect
var _bg: TextureRect
var _plate: Control
var _who := ""
var _typing: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 45
	var bg := UI.picture("res://art/scenes/%s.jpg" % scene, Vector2.ZERO)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_bg = bg
	bg.pivot_offset = get_parent().size / 2
	bg.create_tween().tween_property(bg, "scale", Vector2.ONE * 1.06, 24.0)
	_face = UI.picture("", Vector2.ZERO)
	_face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_face.anchor_top = 0.2
	_face.anchor_bottom = 0.84
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.material = ShaderMaterial.new()
	_face.material.shader = load("res://shaders/emerge.gdshader")
	_face.modulate.a = 0
	add_child(_face)
	var veil := TextureRect.new()
	var g := Gradient.new()
	g.colors = [Color(0.04, 0.03, 0.022, 0), Color(0.04, 0.03, 0.022, 0.94)]
	g.offsets = [0.0, 0.55]
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	veil.texture = gt
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.anchor_top = 0.55
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	if heading != "":
		var t := UI.title(heading, 64, Color("f3dfae"))
		t.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
		t.add_theme_constant_override("outline_size", 16)
		t.position = Vector2(56, 130)
		add_child(t)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.anchor_top = 0.74
	v.offset_left = 72
	v.offset_right = -72
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	_plate = PanelContainer.new()
	_plate.add_theme_stylebox_override("panel", UI.skin("red", 16))
	_plate.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_plate)
	_name = UI.title("", 40, Color("f0ddb2"))
	_plate.add_child(_name)
	_text = UI.label("", 40, UI.TEXT, true)
	_text.add_theme_constant_override("line_spacing", 14)
	v.add_child(_text)
	var skip := UI.button("略过", _end)
	skip.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	add_child(skip)
	skip.position = Vector2(get_parent().size.x - 220, 120)
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	_next()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _typing and _typing.is_running():
			_typing.kill()
			_text.visible_ratio = 1
		else:
			_next()

func _next() -> void:
	_at += 1
	if _at >= lines.size():
		_end()
		return
	Sfx.play("page", 0.05, -8.0)
	var l: Dictionary = lines[_at]
	_speaker(l.who)
	_text.text = l.text
	_text.add_theme_color_override("font_color", UI.DIM.lightened(0.25) if l.who == "n" else UI.TEXT)
	_text.visible_ratio = 0
	_typing = create_tween()
	_typing.tween_property(_text, "visible_ratio", 1.0, minf(Lang.say(l.text).length() * (0.018 if Lang.en else 0.04), 3.5))

func _speaker(who: String) -> void:
	_plate.visible = who != "n"
	if who != "n":
		_name.text = G.get_cfg("heroes", boss).name if who == "b" else G.cfg.story.cast[who]
	if who == _who:
		return
	_who = who
	var pic := UI.portrait(boss if who == "b" else "npc_" + who, get_parent().size * Vector2(1, 0.64)) if who != "n" else null
	# 有人说话时景色退暗，立绘的暗底才不成方块
	_bg.create_tween().tween_property(_bg, "modulate", Color.WHITE if pic == null else Color(0.36, 0.33, 0.31), 0.4)
	var t := create_tween()
	t.tween_property(_face, "modulate:a", 0.0, 0.12)
	t.tween_callback(func(): _face.texture = pic)
	if pic != null:
		t.tween_property(_face, "modulate:a", 1.0, 0.3)

func _end() -> void:
	if is_queued_for_deletion() or has_meta("ending"):
		return
	set_meta("ending", true)
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	await t.finished
	done.emit()
	queue_free()

static func play(host: Control, data: Array, scene_: String, boss_ := "", heading_ := "") -> void:
	if data.is_empty():
		return
	var s := Story.new()
	s.lines = data
	s.scene = scene_
	s.boss = boss_
	s.heading = heading_
	host.add_child(s)
	await s.done
