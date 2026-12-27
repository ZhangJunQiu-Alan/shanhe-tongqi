extends Node

var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func _ready() -> void:
	var path := ProjectSettings.globalize_path("res://../shared/alliance.json")
	G.cfg = {"alliance": JSON.parse_string(FileAccess.get_file_as_string(path))}
	G.player = {"heroes": {"h10": {}}, "title": "", "frame": "", "titles": {}, "frames": {}}
	var catalog: Dictionary = G.cfg.alliance.cosmetics
	check(catalog.titles.size() == 6 and catalog.frames.size() == 5, "配置数量")
	for spec in catalog.titles + catalog.frames:
		var png := "res://art/cosmetics/%s.png" % spec.art
		var frame: bool = spec in catalog.frames
		var raw := Image.new()
		check(raw.load_png_from_buffer(FileAccess.get_file_as_bytes(png)) == OK, png + " 解码")
		check(UI.cosmetic_art(spec.id) != null, png)
		if raw.is_empty():
			continue
		check(raw.get_size() == (Vector2i(512, 512) if frame else Vector2i(640, 128)), png + " 尺寸")
		check(FileAccess.open(png, FileAccess.READ).get_length() <= 250000, png + " 大小")
		check(raw.get_pixel(0, 0).a == 0 and raw.get_pixel(raw.get_width()-1, raw.get_height()-1).a == 0, png + " 透明底")
		var center := raw.get_region(Rect2i(128, 128, 256, 256) if frame else Rect2i(180, 44, 280, 40))
		check(center.get_used_rect().has_area() != frame, png + " 中心")
	for side in [92, 96, 108, 168]:
		var plain := UI.avatar({"hero": "h10"}, side)
		var worn := UI.avatar({"hero": "h10", "frame": catalog.frames[0].id}, side)
		add_child(plain)
		add_child(worn)
		check(plain.get_combined_minimum_size() == worn.get_combined_minimum_size() and worn.get_child_count() == 2, "头像留位")
	for width in [185, 230, 255, 270]:
		var plain := UI.title_plate({}, width)
		var worn := UI.title_plate({"title": catalog.titles[0].id, "titleUntil": G.now() - 1}, width)
		add_child(plain)
		add_child(worn)
		check(plain.get_combined_minimum_size() == worn.get_combined_minimum_size() and not worn.get_child(0).visible, "底牌留位与到期")
		check(worn.get_child(0).get_child(0).text == catalog.titles[0].name, "称号中文名")
	var mall := preload("res://scripts/shop/mall.gd").new()
	add_child(mall)
	var body := VBoxContainer.new()
	body.size.x = 940
	add_child(body)
	var layout := []
	for state in ["未获得", "佩戴", "卸下"]:
		UI.clear(body)
		if state == "佩戴":
			G.player.titles[catalog.titles[0].id] = G.now() + 60000
			G.player.frames[catalog.frames[0].id] = 0
		elif state == "卸下":
			G.player.title = catalog.titles[0].id
			G.player.frame = catalog.frames[0].id
		mall._cosmetics(body)
		await get_tree().process_frame
		await get_tree().process_frame
		var buttons := body.find_children("*", "Button", true, false)
		check(buttons.size() == 11, "管理页条数")
		for i in [0, 6]:
			check(buttons[i].text == state and buttons[i].disabled == (state == "未获得"), state)
		var rects := buttons.map(func(b): return b.get_global_rect())
		if layout.is_empty():
			layout = rects
		check(layout == rects, "管理页按钮位置 " + state)
	var live := {"hero": "h10", "title": G.player.title, "frame": G.player.frame, "titleUntil": G.now() + 60, "frameUntil": G.now() + 60}
	var face := UI.avatar(live, 96)
	var plate := UI.title_plate(live)
	add_child(face)
	add_child(plate)
	var size_before := [face.size, plate.size]
	check(face.get_child(1).visible and plate.get_child(0).visible, "到期前显示")
	await get_tree().create_timer(0.2).timeout
	check(not face.get_child(1).visible and not plate.get_child(0).visible, "到期隐藏")
	check(size_before == [face.size, plate.size], "到期留位")
	G._receive(JSON.stringify({"push": "cosmetic.update", "data": {"title": "", "frame": ""}}))
	check(G.player.title == "" and G.player.frame == "", "到期推送")
	print("COSMETICS ", "OK" if failures == 0 else "FAILED")
	get_tree().quit(failures)
