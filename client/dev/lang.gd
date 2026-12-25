extends SceneTree
## 逐条填入样例文字，核对英文界面不残留中文。godot --headless --path client --script res://dev/lang.gd
func _init() -> void:
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://lang.json")).en
	var b = load("res://scripts/core/lang.gd").Book.new()
	b.fill(en)
	var han := RegEx.create_from_string("[一-龥]")
	var bad := 0
	for k in en:
		var s: String = k
		for i in 6:
			s = s.replace("{%d}" % i, str(i + 3))
		var out: String = b.say(s)
		if han.search(out) or out.contains("{"):
			bad += 1
			print(s, "  =>  ", out)
	for s in ["1 级", "改建主城至二级（1/2）", " ·  改建主城至二级\n ·  收取城中物资", "0 级", "第7队 占领 00:02", "主城 8", "城主ab12    体力 12    功勋 3", "粮食 +5%、武力 +3%"]:
		print(s, " => ", b.say(s))
	print("LANG ", en.size(), " bad ", bad)
	quit()
