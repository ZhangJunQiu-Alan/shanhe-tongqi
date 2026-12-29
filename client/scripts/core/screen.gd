class_name GameScreen extends Control
var main
var body: VBoxContainer

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	UI.cover(m)
	var i: Vector2 = main.insets()
	m.add_theme_constant_override("margin_top", int(i.x) + 20)
	m.add_theme_constant_override("margin_bottom", int(i.y))
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_right", 28)
	add_child(m)
	body = VBoxContainer.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(body)
	setup()
	G.player_changed.connect(refresh)
	refresh()

## 页底固定的操作区，在底栏之上；用者先清再添，空着时自行收起。
var _foot: VBoxContainer
func foot() -> VBoxContainer:
	if _foot == null:
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UI.skin("slab_hot", 20))
		frame.hide()
		body.add_child(frame)
		_foot = UI.col(frame, 10)
		_foot.child_order_changed.connect(func(): frame.visible = _foot.get_child_count() > 0)
	return _foot

func setup() -> void:
	pass

func refresh() -> void:
	pass
