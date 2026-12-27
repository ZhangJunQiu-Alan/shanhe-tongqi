extends "res://dev/tour.gd"
## 寻盟与创建巡览，连 dev/seek.mjs 的布景服。

func _ready() -> void:
	numbered = true
	delay = 0.65
	DirAccess.make_dir_recursive_absolute(out)
	await ready_up()
	await rich(8, 3)
	await enlist()
	for attempt in 20:
		var ready = await G.req("alliance.search", {"query": "听涛会"}, true)
		if ready != null and not ready.alliances.is_empty():
			break
		if attempt == 19:
			_fail("布景服无同盟")
			return
		await wait(0.25)

	var g: Node = main.panels.guild
	await g.open()
	await shot("推荐同盟")
	await _press("换一批同盟")
	await shot("换一批同盟")
	await _press("战力排行")
	await shot("战力排行")
	await _press("全部同盟")
	await wait(delay)
	var list: ScrollContainer = UI.top_modal().find_child("GuildResults", true, false).get_parent()
	var count := 0
	for i in 15:
		list.scroll_vertical = 100000
		await wait(0.22)
		count = list.get_child(0).get_child_count()
		if count >= 12:
			break
	if count < 12:
		_fail("全部同盟未加载到末页")
		return
	list.scroll_vertical = 100000
	await shot("全部同盟滚到底")

	await _press("筛选")
	await shot("筛选浮层")
	await _press("只看未满员")
	await _press("只看我达标的")
	await _press("需申请")
	await shot("筛选后")
	await _press("筛选")
	await _press("只看未满员")
	await _press("只看我达标的")
	await _press("不限")
	var search: LineEdit = UI.top_modal().find_child("GuildSearch", true, false)
	search.text = "长风"
	search.text_changed.emit(search.text)
	await shot("搜索有结果", 0.9)
	await _press("申请加入")
	await shot("申请弹窗")
	UI.close_modal()
	await wait(0.3)
	search.text = "无此同盟"
	search.text_changed.emit(search.text)
	search.text_submitted.emit(search.text)
	await shot("搜索无结果")

	await _press("创建同盟")
	await shot("创建同盟默认")
	await _press("FlagForm4")
	await _press("FlagColor5")
	await shot("换旗样换旗色")
	var tag: LineEdit = UI.top_modal().find_child("GuildTag", true, false)
	tag.text = "长风万里"
	tag.text_changed.emit(tag.text)
	await shot("四字简称")
	var coin = G.player.resources.coin
	G.player.resources.coin = 0
	UI.refresh_modal(true)
	await shot("铜钱不足")
	G.player.resources.coin = coin
	UI.refresh_modal(true)
	await _press("创建同盟")
	for i in 30:
		if G.player.allianceId != null and g.info.get("alliance", {}).get("id") == G.player.allianceId:
			break
		await wait(0.25)
	if G.player.allianceId == null or g.info.get("alliance", {}).get("id") != G.player.allianceId:
		_fail("创建同盟失败")
		return
	g.pages.profile.edit()
	await shot("编辑资料")
	print("DONE")
	get_tree().quit()

func _press(key: String) -> void:
	var modal := UI.top_modal()
	if modal != null:
		for b in modal.find_children("*", "Button", true, false):
			if not b.disabled and b.is_visible_in_tree() and (b.name == key or b.text.contains(key)):
				b.pressed.emit()
				await wait(0.24)
				return
	_fail("未找到按钮 " + key)

func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
