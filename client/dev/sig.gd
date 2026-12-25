extends Node
## 名将专属战法的战场演出，与受击、倒地、溃退。--only=skill4,skill7 只看几个。不打进安装包。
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
	main.add_child(b)
	await _wait(2.4)
	b.set_process(false)
	for c in b.get_children():
		if c is ColorRect and c.z_index == 5:
			c.visible = false
	var us: Array = b.units.values()
	var mine: Dictionary = us.filter(func(u): return not u.top)[0]
	var foes: Array = us.filter(func(u): return u.top)
	for id in Signature.BEAT:
		if only.size() and not id in only:
			continue
		var s := Signature.new()
		s.tactic = id
		s.from = mine.home
		s.foes.assign((foes if not id in ["skill4", "skill14"] else [foes[0]]).map(func(x): return x.home))
		s.shake = b._punch
		b.area.add_child(s)
		for k in [0.4, 0.75, 1.0]:
			while is_instance_valid(s) and s._t < Signature.BEAT[id] * k:
				await get_tree().process_frame
			_shot("%s-%d" % [id, k * 100])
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
