extends Node
## 逐品播放引弓、海报与升星，按时刻截图。不打进安装包。--only=omen|poster|rise
var main
var out := ""
var _host: Control
var _worst := 0.0

func _process(d: float) -> void:
	_worst = maxf(_worst, d)
	if OS.has_feature("movie"):
		RenderingServer.force_draw(false)

func shot(name_: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], 0.9)

func film(name_: String, times: Array) -> void:
	var was := 0.0
	for t in times:
		await get_tree().create_timer(t - was).timeout
		was = t
		shot("%s-%03d" % [name_, int(t * 100)])

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.8).timeout
	UI.close_all()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	_host = Control.new()
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host.z_index = 45
	main.add_child(_host)
	if only in ["", "poster"]:
		for x in [["h10", 1.0], ["h9", 1.0], ["h5", 1.6], ["h6", 3.0], ["h4", 5.2], ["h26", 5.2], ["h73", 3.0]]:
			var p := Poster.new()
			p.hero = x[0]
			_host.add_child(p)
			_worst = 0
			p.run()
			var end: float = x[1]
			await film("poster-" + x[0], [end * 0.12, end * 0.25, end * 0.4, end * 0.55, end * 0.75, end + 0.6])
			print("POSTER %s 最慢帧 %.0fms" % [x[0], _worst * 1000])
			p.queue_free()
	if only in ["", "omen"]:
		for q in ["优", "绝", "天", "神"]:
			var o := Omen.new()
			o.best = q
			o.fresh = q != "优"
			_host.add_child(o)
			o.run()
			await get_tree().create_timer(0.7).timeout
			o._drag = 0.0
			o.create_tween().tween_property(o, "_pull", 1.0, 0.6)
			await film("omen-%s-a" % ["良", "优", "绝", "天", "神"].find(q), [0.1, 0.75])
			o._loosed = true
			await film("omen-%s-b" % ["良", "优", "绝", "天", "神"].find(q), [0.4, 0.8, 1.15, 1.6, 2.2])
			o.queue_free()
	if only in ["", "rise"]:
		var s = preload("res://scripts/reveal.gd").new()
		s.results = [{"heroId": "h10", "quality": "良", "duplicate": true, "stars": 2, "shards": 0}, {"heroId": "h6", "quality": "天", "duplicate": true, "stars": 3, "shards": 0}, {"heroId": "h4", "quality": "神", "duplicate": true, "stars": 5, "shards": 120}, {"heroId": "h9", "quality": "优", "duplicate": false, "stars": 0, "shards": 0}]
		main.add_child(s)
		await get_tree().create_timer(0.5).timeout
		s._omen.skip = true
		await film("rise", [0.35, 0.65, 0.95, 1.5, 1.9, 2.4, 3.2, 3.9, 4.6, 6.0])
		for i in 40:
			await get_tree().create_timer(0.2).timeout
			for c in s.get_children():
				if c is Poster:
					c._tapped = true
		shot("rise-990")
	print("DONE")
	get_tree().quit()
