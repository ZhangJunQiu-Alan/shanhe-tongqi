extends Node
## 摆拍一场势均力敌的战斗：列阵、冲锋、箭雨、战法、结算。不打进安装包。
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
	await _wait(1.0)
	UI.close_all()
	var b = load("res://scripts/battle.gd").new()
	b.report = JSON.parse_string(FileAccess.get_file_as_string(out + "/r1.json"))
	b.rewards = {"food": 1200, "coin": 300, "xp": 80}
	main.add_child(b)
	# --fast=2|4：按该倍速整场打完，不跳过，看演出会不会叠在一起
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--fast="):
			b.speed = float(arg.trim_prefix("--fast="))
			var t0 := Time.get_ticks_msec()
			var k := 0
			while b.log_label.visible:
				await _wait(1.0)
				k += 1
				if k % 3 == 0:
					var shows := 0
					for c in b.find_children("*", "", true, false):
						if c is Signature:
							shows += 1
					print("SHOWS ", shows)
					_shot("f%02d" % k)
			await _wait(2.2)
			_shot("90-result")
			print("TOOK ", (Time.get_ticks_msec() - t0) / 1000.0)
			print("DONE")
			get_tree().quit()
			return
	# --strip=起,止：逐帧连拍，看动作顺不顺
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--strip="):
			var span := arg.trim_prefix("--strip=").split(",")
			await _wait(float(span[0]))
			var ims := []
			var t1 := Time.get_ticks_msec() + int((float(span[1]) - float(span[0])) * 1000)
			while Time.get_ticks_msec() < t1:
				await _wait(0.06)
				RenderingServer.force_draw(false)
				var im := get_viewport().get_texture().get_image()
				im.resize(270, 600)
				ims.append(im)
			for i in ims.size():
				ims[i].save_png("%s/s%03d.png" % [out, i])
			print("DONE")
			get_tree().quit()
			return
	await _wait(1.4)
	_shot("01-formed")
	var seen := {}
	var n := 1
	for i in 900:
		await get_tree().process_frame
		if b.log_label.visible == false:
			break
		for u in b.units.values():
			if u.squad.acting and u.squad.position.distance_to(u.home) > 180 and not seen.has("charge" + u.troop):
				seen["charge" + u.troop] = 1
				n += 1
				_shot("%02d-charge-%s" % [n, u.troop])
		for c in b.field.get_children():
			if c is Volley and c._t > 0.6 and not seen.has("volley%s" % c.fire):
				seen["volley%s" % c.fire] = 1
				n += 1
				_shot("%02d-volley-%s" % [n, c.fire])
		if i == 420:
			n += 1
			_shot("%02d-mid" % n)
	b.speed = 4.0
	b.skipping = true
	while b.log_label.visible:
		await _wait(0.2)
	await _wait(2.2)
	_shot("90-result")
	print("DONE")
	get_tree().quit()

## 窗口被遮住时系统会停画，录像须强制出帧
func _process(_d: float) -> void:
	if "--write-movie" in OS.get_cmdline_args() or OS.has_feature("movie"):
		RenderingServer.force_draw(false)
