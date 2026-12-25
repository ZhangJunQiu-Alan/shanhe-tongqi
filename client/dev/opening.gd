extends "res://dev/tour.gd"
## 序章与第一章走一遍：真按屏幕上的落点，逐步截图。不打进安装包。--from=city 跳过序章，--stray 顺带试点别处。
var began := 0

func tap(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	get_viewport().push_input(m, true)
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = on
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await wait(0.06)

func _say(x: String) -> void:
	print("LOG %5.1f %s" % [(Time.get_ticks_msec() - began) / 1000.0, x])

func _ready() -> void:
	numbered = true
	Sfx.guide = true
	while not G.online or main.current == "":
		await wait(0.1)
	began = Time.get_ticks_msec()
	var pro: Node = main._over
	if has("skip"):
		await _skips(pro)
		return
	if arg("from") == "city":
		pro.queue_free()
	var last := 0.0
	while is_instance_valid(pro) and not pro.is_queued_for_deletion():
		await wait(0.25)
		last += 0.25
		if not is_instance_valid(pro):
			break
		var story: Array = pro.get_children().filter(func(c): return c is Story and not c.is_queued_for_deletion())
		if last >= 1.75:
			last = 0
			snap("pro")
			for s in story:
				s._next()
			for b in pro.get_children():
				if b is Button and b.text == "接掌城印" and b.modulate.a > 0.9:
					_say("接印")
					await tap(b.get_global_rect().get_center())
	_say("进城")
	if arg("only") == "pro":
		await shot("in", 1.0)
		get_tree().quit()
		return
	var guide: Node = main.get_children().filter(func(c): return c.get("rebuild") != null)[0]
	var was := ""
	var idle := 0.0
	while G.quest().chapter == 1 and Time.get_ticks_msec() - began < 200000:
		await wait(0.3)
		idle += 0.3
		if idle > 0.8 and fmod(idle, 0.9) < 0.3:
			snap("run")
		if not guide.led or not is_instance_valid(guide.target) or main.screen.zoom != main.screen._near_to:
			continue
		await wait(1.2)
		var t = guide.target
		if not is_instance_valid(t):
			continue
		var what := "%s %s" % [G.quest().id, t.text if t is Button and t.text != "" else str(t.get_groups()) if t.get_groups().size() else t.name]
		_say(what)
		snap("tap")
		if has("stray"):
			await tap(Vector2(540, main.size.y - 60))
			await tap(Vector2(1000, 60) if not "res" in what else Vector2(900, 1500))
			if main.current != "city":
				_say("误点漏过 %s" % main.current)
		if not is_instance_valid(t):
			_say("误点之后目标没了")
			continue
		await tap(t.get_global_rect().get_center())
		if what == was:
			_say("重复 %s" % what)
		was = what
		idle = 0
		await wait(0.5)
	_say("止于 %s 残 %s 库存 %s" % [G.quest().id, G.player.ruined, G.player.resources])
	await shot("after", 3.0)
	await shot("after2", 2.0)
	print("DONE")
	get_tree().quit()

## 跳过序章、跳过指引，再从设置重看，各走一遍。
func _skips(pro: Node) -> void:
	await wait(2.0)
	await tap(pro._skip.get_global_rect().get_center())
	await shot("title", 1.8)
	await wait(3.5)
	_say("跳过序章后 尚在 %s" % is_instance_valid(pro))
	var guide: Node = main.get_children().filter(func(c): return c.get("rebuild") != null)[0]
	await wait(1.0)
	_say("带路 %s" % guide.led)
	await tap(guide.leave.get_global_rect().get_center())
	await wait(1.0)
	await shot("free")
	_say("跳过指引后 带路 %s 压暗 %s" % [guide.led, guide.shade.visible])
	await tap(Vector2(120, main.size.y - 60))
	await shot("map", 1.0)
	_say("此时所在 %s" % main.current)
	main.prologue()
	await wait(1.0)
	var again: Node = main._over
	await tap(again._skip.get_global_rect().get_center())
	await wait(5.0)
	await shot("again")
	_say("重看后 尚在 %s" % is_instance_valid(again))
	print("DONE")
	get_tree().quit()
