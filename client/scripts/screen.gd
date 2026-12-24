class_name GameScreen extends Control
var main
var body: VBoxContainer

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	var i: Vector2 = main.insets()
	m.add_theme_constant_override("margin_top", int(i.x) + 20)
	m.add_theme_constant_override("margin_bottom", int(i.y) - 110)
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_right", 28)
	add_child(m)
	body = VBoxContainer.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(body)
	setup()
	G.player_changed.connect(refresh)
	refresh()

func setup() -> void:
	pass

func refresh() -> void:
	pass
