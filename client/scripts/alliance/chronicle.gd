extends "page.gd"
## 天下大事：全区事件。

func open() -> void:
	var s := {"rows": []}
	var m := await load_page("天下大事", func(b):
		if s.rows.is_empty():
			GuildLook.empty(b, "暂无天下大事", "i_events")
		else:
			guild.pages.logs.timeline(b, s.rows, _describe), func():
		var d = await guild.request("chronicle.list", {}, true)
		if d == null:
			return false
		s.rows = d.get("rows", [])
		return true)
	if m != null:
		m.remove_meta("alliance")
		var pushed := func(kind: String, entry):
			if kind == "chronicle":
				s.rows.push_front(entry)
				if s.rows.size() > 60:
					s.rows.pop_back()
				if UI.top_modal() == m:
					UI.refresh_modal(true)
		G.pushed.connect(pushed)
		m.tree_exiting.connect(func(): G.pushed.disconnect(pushed), CONNECT_ONE_SHOT)

func _describe(x: Dictionary) -> Dictionary:
	var text := str(x.get("text", ""))
	var art := "e_pass"
	if text.begins_with("同盟赛季第") or text.begins_with("赛季进入"):
		art = "e_settle"
	elif text.contains("宣战") or text.contains("战争") or text.contains("攻破") or text.contains("拆除"):
		art = "e_war"
	elif text.contains("攻占了") or text.contains("夺取了"):
		art = "e_city"
	elif text.begins_with("天下大势"):
		art = "e_build"
	return {"text": text, "art": art}
