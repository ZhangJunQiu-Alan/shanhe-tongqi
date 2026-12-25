extends Node
## 名将专属战法的战场演出，与受击、倒地、溃退。--only=skill4,skill7 只看几个；--top 换作上方出手；--strip 每招匀取十帧拼成一条，并报绘制次数；--play 照实演一小段战斗，看救治、掉血与战果。不打进安装包。
var main
var out := ""

func _shot(n: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await _wait(0.2)
	await _wait(0.8)
	UI.close_all()
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	var b = load("res://scripts/battle.gd").new()
	b.report = JSON.parse_string(FileAccess.get_file_as_string("res://dev/battle.json"))
	b.report.rounds = []
	if "--play" in OS.get_cmdline_user_args():
		await _show(b)
		return
	main.add_child(b)
	await _wait(2.4)
	b.set_process(false)
	for c in b.get_children():
		if c is ColorRect and c.z_index == 5:
			c.visible = false
	var us: Array = b.units.values()
	var mine: Dictionary = us.filter(func(u): return not u.top)[0]
	var foes: Array = us.filter(func(u): return u.top)
	var top := "--top" in OS.get_cmdline_user_args()
	var doer: Dictionary = foes[0] if top else mine
	var theirs: Array = us.filter(func(u): return u.top != top)
	for id in Signature.BEAT:
		if only.size() and not id in only:
			continue
		var s := Signature.new()
		s.tactic = id
		s.from = doer.home
		s.top = top
		var t := G.get_cfg("tactics", id)
		if t.kind == "heal":
			s.allies.assign(us.filter(func(u): return u.top == top).slice(0, int(t.targets)).map(func(x): return x.home))
		else:
			s.foes.assign(theirs.slice(0, int(t.targets)).map(func(x): return x.home))
		var strip := "--strip" in OS.get_cmdline_user_args()
		if not strip:
			s.shake = b._punch
		b.area.add_child(s)
		b.area.move_child(s, b.field.get_index() + 1)
		if strip:
			await _strip(s, id + ("t" if top else ""))
			continue
		for k in [0.4, 0.75, 1.0]:
			while is_instance_valid(s) and s._t < Signature.BEAT[id] * k:
				await get_tree().process_frame
			# 存图会卡一下，其后首帧画面不全：先定格两帧再拍
			s.set_process(false)
			await get_tree().process_frame
			await get_tree().process_frame
			_shot("%s%s-%03d" % [id, "t" if top else "", k * 100])
			s.set_process(true)
		await _wait(0.7)
	if only.is_empty() or "men" in only:
		foes[0].squad.hit(true)
		await _wait(0.16)
		_shot("x-hit")
		foes[1].squad.thin(foes[1].full * 0.5, foes[1].full)
		foes[2].squad.thin(0, foes[2].full)
		mine.squad.clash = true
		mine.squad.position = foes[0].home + Vector2(0, 170)
		await _wait(0.25)
		_shot("x-fall")
		await _wait(0.55)
		_shot("x-rout")
		await _wait(0.6)
		_shot("x-rout2")
	print("DONE")
	get_tree().quit()

## 逐帧手摇，免得存图拖慢节拍。
func _strip(s: Signature, n: String) -> void:
	s.set_process(false)
	var end: float = Signature.BEAT[s.tactic] + 0.33
	var wide: Image
	var most := 0
	s.hide()
	for i in 3:
		await get_tree().process_frame
	var rest := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	s.show()
	for i in 10:
		var goal := end * (i + 0.6) / 9.6
		while s._t < goal - 0.001:
			s.step(minf(1 / 60.0, goal - s._t))
			await get_tree().process_frame
		await get_tree().process_frame
		RenderingServer.force_draw(false)
		most = maxi(most, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		var im := get_viewport().get_texture().get_image()
		im.resize(270, 600, Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_RGB8)
		if wide == null:
			wide = Image.create(1350, 900, false, Image.FORMAT_RGB8)
		wide.blit_rect(im, Rect2i(0, 34, 270, 450), Vector2i(i % 5 * 270, i / 5 * 450))
	wide.save_png("%s/%s.png" % [out, n])
	print("SHOT ", n, " 绘制 ", most - rest)
	s.queue_free()

## 救治满员与残部各一次，再一次兼伤兼救，接战果。
func _show(b: Control) -> void:
	b.report.sides[0][0].heroId = "h2"
	b.report.sides[0][1].heroId = "h31"
	b.report.sides[1][0].heroId = "h29"
	var hit := func(id: String, damage: int, heal: int, left: int) -> Dictionary:
		return {"id": id, "damage": damage, "heal": heal, "shield": 0, "troopsLeft": left, "morale": 60, "fx": []}
	b.report.rounds = [{"actions": [
		{"actor": "1-0", "type": "tactic", "tacticId": "skill29", "moraleAfter": 0, "targets": [hit.call("1-0", 0, 0, 1500), hit.call("1-1", 0, 0, 1500)]},
		{"actor": "0-1", "type": "tactic", "tacticId": "skill31", "moraleAfter": 0, "targets": [hit.call("0-1", 0, 0, 1500), hit.call("1-0", 700, 0, 800), hit.call("1-2", 500, 0, 1000), hit.call("0-2", 0, 90, 1500)]},
		{"actor": "0-0", "type": "tactic", "tacticId": "skill2", "moraleAfter": 0, "targets": [hit.call("0-0", 0, 120, 1500), hit.call("0-1", 0, 240, 1500), hit.call("0-2", 0, 0, 1500)]}]}]
	main.add_child(b)
	for i in 46:
		await _wait(0.3)
		_shot("play-%02d" % i)
	print("DONE")
	get_tree().quit()
