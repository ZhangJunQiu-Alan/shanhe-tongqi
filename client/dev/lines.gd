extends "res://dev/tour.gd"
## 台词最长的几位：招募海报、生平页的版面。不打进安装包。
func _ready() -> void:
	await ready_up(0.8)
	for id in ["h100", "h85", "h7", "h33", "h26"]:
		var p := Poster.new()
		p.hero = id
		p.z_index = 60
		main.add_child(p)
		p.run()
		await shot("line-%s" % id, 6.0)
		p.queue_free()
	for id in ["h33", "h1"]:
		main.panels.hero(id)
		await wait(0.6)
		for b in UI._modals.back().find_children("*", "Button", true, false):
			if b.text == "生平":
				b.pressed.emit()
				break
		await shot("bio-%s" % id, 0.8)
		UI.close_all()
	var n := 0
	for h in G.cfg.heroes:
		for k in ["meet", "cast", "again", "win"] if Voice.LINES.has(h.id) else ["meet"]:
			if not ResourceLoader.exists("res://audio/%s.ogg" % Voice.path(h.id, k)):
				print("缺录音 ", h.id, k)
			else:
				n += 1
	print("LINES 录音 %d" % n)
	get_tree().quit()
