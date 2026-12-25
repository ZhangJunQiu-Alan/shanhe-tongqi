extends Node
## 逐个播放战法特写，全屏版与短版各一遍，供录像检查。不打进安装包。
var main
var out := ""
var _worst := 0.0
var _sum := 0.0
var _n := 1

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.6).timeout
	UI.close_all()
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.z_index = 45
	main.add_child(host)
	host.add_child(UI.picture("res://art/scenes/battle.jpg", Vector2(1080, 2400)))
	print("START ", Engine.get_frames_drawn())
	var foe := false
	for id in ["h14", "h7", "h13", "h2", "h29"]:
		for full in [true, false]:
			var h := G.get_cfg("heroes", id)
			var t := G.get_cfg("tactics", h.tacticId)
			var c := CutIn.new()
			c.hero = id
			c.title = t.name
			c.kind = t.kind
			c.troop = h.troop
			c.foe = foe
			c.words = Voice.text(id, "cast" if full else "again")
			if "--shots" in OS.get_cmdline_user_args():
				get_tree().create_timer(0.75 if full else 0.4).timeout.connect(func():
					RenderingServer.force_draw(false)
					get_viewport().get_texture().get_image().save_png("%s/%s-%s.png" % [out, id, full]))
			c.full = full
			host.add_child(c)
			_worst = 0.0
			_sum = 0.0
			_n = 0
			await c.run()
			print("CUT %s full=%s 帧均 %.1fms 最差 %.1fms" % [id, full, _sum / _n * 1000, _worst * 1000])
		foe = not foe
	print("DONE")
	get_tree().quit()

## 窗口被遮住时系统会停画，录像须强制出帧
func _process(d: float) -> void:
	_worst = maxf(_worst, d)
	_sum += d
	_n += 1
	if "--write-movie" in OS.get_cmdline_args() or OS.has_feature("movie"):
		RenderingServer.force_draw(false)
