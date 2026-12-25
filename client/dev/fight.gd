extends "res://dev/tour.gd"
## 摆拍一场势均力敌的战斗，截开场、接战、混战、放战法、溃败、结算六个时刻，并报绘制次数与帧耗时。不打进安装包。
## --ground=wood 换地貌；--foe 换守方来看；--heroes=h1,h2… 依次换将，看各兵种；--terrain 带地利题字；--ranks=8,5,3,10,5,1 各队等级，--arms=horse,cart… 各队兵种，先我后敌；--fast=2|4 按该倍速整场打完；--strip=起,止 逐帧连拍；--skip=秒 到时按下跳过。
var b
var _ms := []
var _cpu := []
var _gpu := []
var _calls := []
var _last := 0

func _ready() -> void:
	await ready_up(1.0)
	b = load("res://scripts/battle/battle.gd").new()
	b.report = JSON.parse_string(FileAccess.get_file_as_string("res://dev/battle.json"))
	b.report.ground = arg("ground", "plain")
	var who := arg("heroes").split(",", false)
	for i in who.size():
		b.report.sides[i / 3][i % 3].heroId = who[i]
	var ranks := arg("ranks").split(",", false)
	for i in ranks.size():
		b.report.sides[i / 3][i % 3].rank = int(ranks[i])
	var arms := arg("arms").split(",", false)
	for i in arms.size():
		b.report.sides[i / 3][i % 3].troop = arms[i]
	if has("foe"):
		b.report.side = 1
	if has("terrain"):
		b.report.terrain = [{"side": 0, "id": "road", "text": "据道而战，士卒不疲"}, {"side": 1, "id": "wood", "text": "依林设伏，弓矢难及"}]
	_crush()
	b.rewards = {"food": 1200, "coin": 300, "xp": 80}
	Sfx.pace = float(arg("fast", "1"))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.add_child(b)
	var t0 := Time.get_ticks_msec()
	_last = Time.get_ticks_usec()
	if has("strip") or arg("strip") != "":
		await _strip(arg("strip").split(","))
	elif arg("fast") != "":
		var k := 0
		while b.log_label.visible:
			await wait(1.0)
			k += 1
			if k % 3 == 0:
				snap("f%02d" % k)
		await wait(2.2)
		snap("90-result")
	elif arg("skip") != "":
		await wait(float(arg("skip")))
		b._tools.get_child(1).pressed.emit()
		await wait(2.5)
		snap("90-skipped")
		print("SKIP ", not b.log_label.visible)
	else:
		await _six()
	print("TOOK ", (Time.get_ticks_msec() - t0) / 1000.0)
	_say()
	print("DONE")
	get_tree().quit()

## 末回合让敌军一部覆没，好看溃败；平时只演四个回合。
func _crush() -> void:
	var last: Dictionary = b.report.rounds[-1].actions[-2]
	for t in last.targets:
		if t.id == "1-0":
			t.damage += t.troopsLeft
			t.troopsLeft = 0
	b.report.rounds[-1].actions.pop_back()
	if arg("fast") == "":
		b.report.rounds = [0, 3, 4, 7].map(func(i): return b.report.rounds[i])

func _six() -> void:
	await wait(0.35)
	snap("1-open")
	await wait(1.1)
	snap("2-meet")
	await wait(1.4)
	snap("3-clash")
	await wait(2.0)
	snap("3-melee")
	_time()
	var seen := {}
	while b.log_label.visible:
		await get_tree().process_frame
		for c in b.area.get_children():
			if c is Signature and not seen.has(c.tactic) and c._t > Signature.BEAT[c.tactic] * 0.85:
				seen[c.tactic] = 1
				snap("4-cast-" + c.tactic)
		for u in b.units.values():
			if u.squad.acting and not seen.has(u.troop) and u.squad.position.distance_to(u.home) > 120:
				seen[u.troop] = 1
				snap("3-charge-" + u.troop)
		if b.units["1-0"].hp.value <= 0 and not seen.has("rout"):
			seen.rout = 1
			for i in 6:
				await wait(0.4)
				snap("5-rout%d" % i)
	await wait(2.2)
	snap("6-result")

## 士卒一帧所耗，连算百次取均值。
func _time() -> void:
	if b.get("army") == null:
		return
	var t := Time.get_ticks_usec()
	for i in 100:
		b.army._process(0.0)
	print("METER 士卒脚本 %.2f 毫秒/帧，%d 个" % [(Time.get_ticks_usec() - t) / 100000.0, b.army._n])

func _strip(span: PackedStringArray) -> void:
	await wait(float(span[0]))
	var ims := []
	var t1 := Time.get_ticks_msec() + int((float(span[1]) - float(span[0])) * 1000)
	while Time.get_ticks_msec() < t1:
		await wait(0.1)
		RenderingServer.force_draw(false)
		var im := get_viewport().get_texture().get_image()
		im.resize(270, 600)
		im.convert(Image.FORMAT_RGB8)
		ims.append(im)
	# 每十帧拼成一条
	for k in ceili(ims.size() / 10.0):
		var wide := Image.create(1350, 1200, false, Image.FORMAT_RGB8)
		for i in mini(10, ims.size() - k * 10):
			wide.blit_rect(ims[k * 10 + i], Rect2i(0, 0, 270, 600), Vector2i(i % 5 * 270, i / 5 * 600))
		wide.save_png("%s/s%02d.png" % [out, k])

func _process(_d: float) -> void:
	# 窗口被遮住时系统会停画，录像须强制出帧
	if recording():
		RenderingServer.force_draw(false)
	if b == null or not is_instance_valid(b) or not b.is_inside_tree() or not b.log_label.visible:
		return
	var vp := get_viewport().get_viewport_rid()
	var now := Time.get_ticks_usec()
	_ms.append((now - _last) / 1000.0)
	_last = now
	_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
	_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

## 场上所报与战报逐条相加须一致。
func _match() -> void:
	var sum := {}
	for r in b.report.rounds:
		for a in r.actions:
			for t in a.targets:
				var x: Dictionary = sum.get_or_add(t.id, {"left": 0, "lost": 0, "dealt": 0})
				x.left = int(t.troopsLeft)
				x.lost += int(t.damage)
				if t.id != a.actor and a.type in ["normal", "combo", "tactic", "open", "follow", "riposte", "tide", "brink", "slay"]:
					sum.get_or_add(a.actor, {"left": 0, "lost": 0, "dealt": 0}).dealt += int(t.damage)
	var bad := 0
	for k in sum:
		var u: Dictionary = b.units[k]
		if int(u.hp.value) != sum[k].left or u.lost != sum[k].lost or u.dealt != sum[k].dealt:
			bad += 1
			print("MISMATCH ", k, sum[k], " ", u.hp.value, " ", u.lost, " ", u.dealt)
	print("MATCH 与战报不符 %d 将，共 %d 将" % [bad, sum.size()])

func _say() -> void:
	_match()
	for x in [["绘制", _calls], ["整帧毫秒", _ms], ["提交毫秒", _cpu], ["GPU毫秒", _gpu]]:
		var v: Array = x[1]
		v.sort()
		if v.size():
			print("METER %s 中位 %.2f 九成五 %.2f 最高 %.2f（%d 帧）" % [x[0], v[v.size() / 2], v[int(v.size() * 0.95)], v[-1], v.size()])
