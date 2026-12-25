extends Node
## 逐个编译全部脚本：godot --headless --path client res://dev/parse.tscn
func _ready() -> void:
	var bad := 0
	var todo := ["res://scripts", "res://dev"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd") and f != "parse.gd":
				var s = load(dir + "/" + f)
				if s == null or not s.can_instantiate():
					bad += 1
					print("BAD ", dir, "/", f)
	print("PARSE ", "OK" if bad == 0 else "FAILED")
	get_tree().quit(bad)
