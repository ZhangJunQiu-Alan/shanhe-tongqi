extends "res://dev/tour.gd"
## 版面稳定巡检：把每一页的页签、格子逐个点过，凡未变内容的控件挪了位置便记一笔。不打进安装包。
var bad := {}
var seen := 0

## 页上固定之物：弹窗外框、标题、关闭、页签、可点格子。键由所处层级与次序得来。
func _anchors() -> Dictionary:
	var out := {}
	var top := UI.top_modal()
	var from: Node = top if top != null else main.screen
	if from == null:
		return out
	if top != null and not top.get_meta("body").get_parent() is ScrollContainer:
		return out
	if top != null:
		for c in top.get_children():
			if c is PanelContainer:
				out["外框"] = c.get_global_rect()
				var head: Control = c.get_child(0).get_child(0)
				out["标题栏"] = head.get_global_rect()
				out["滚动区"] = top.get_meta("body").get_parent().get_global_rect()
	for n in from.find_children("*", "Button", true, false):
		if n.is_queued_for_deletion() or not n.is_visible_in_tree():
			continue
		if true:
			var id := "%s:%s" % ["签" if n.has_meta("tab") else "格" if n.has_meta("cell") else "钮", _name(n)]
			while out.has(id):
				id += "'"
			out[id] = n.get_global_rect()
	return out

func _name(n: Button) -> String:
	if n.text != "":
		return n.text
	for l in n.find_children("*", "Label", true, false):
		if l.text != "":
			return l.text
	return "?"

## 当前选中的页签
func _on() -> String:
	var out := ""
	for n in _list("tab"):
		if n.get_theme_stylebox("normal").texture == UI.skin("tab_on").texture:
			out += _name(n) + "/"
	return out

func _list(kind: String) -> Array:
	var top := UI.top_modal()
	var from: Node = top if top != null else main.screen
	return from.find_children("*", "Button", true, false).filter(func(n): return n.has_meta(kind) and n.is_visible_in_tree() and not n.disabled and not n.is_queued_for_deletion())

func _settle() -> void:
	await wait(0.25)

func _compare(page: String, act: String, was: Dictionary, now: Dictionary, frame_only := false) -> void:
	seen += 1
	for k in was:
		if not now.has(k) or frame_only and k.left(1) in ["格", "钮"]:
			continue
		var a: Rect2 = was[k]
		var b: Rect2 = now[k]
		if k == "滚动区" and frame_only:
			b.size.y = a.size.y # 换页后底部多出固定详情区，不算挪动
		if a.position.distance_to(b.position) > 1.5 or a.size.distance_to(b.size) > 1.5:
			var note := "%s | %s | %s %s → %s" % [page, act, k, a, b]
			bad[note] = true
			print("MOVE ", note)

func check(page: String, open: Callable) -> void:
	UI.close_all()
	await open.call()
	await wait(0.75)
	var depth := UI._modals.size()
	var had := seen
	if depth == 0 and not page.begins_with("页-"):
		print("MISS ", page, " 没有打开")
		return
	var base := _anchors()
	UI.refresh_modal(true)
	await _settle()
	_compare(page, "刷新", base, _anchors())
	for i in _list("tab").size():
		var tabs := _list("tab")
		if i >= tabs.size():
			break
		var was := _anchors()
		var t := _name(tabs[i])
		tabs[i].pressed.emit()
		await _settle()
		if UI._modals.size() != depth:
			break
		_compare(page, "页签「%s」" % t, was, _anchors(), true)
		await _cells(page + "/" + t, depth)
	if _list("tab").is_empty():
		await _cells(page, depth)
	print("PAGE %s 比较 %d 次" % [page, seen - had])
	UI.close_all()

## 加减数量之类就地改动的按钮
func _steps(page: String, depth: int) -> void:
	for t in ["＋", "－", "最多", "撤下", "一键上阵"]:
		for n in get_tree().root.find_children("*", "Button", true, false):
			if n.text == t and n.is_visible_in_tree() and not n.disabled and not n.is_queued_for_deletion():
				var was := _anchors()
				n.pressed.emit()
				await _settle()
				if UI._modals.size() == depth:
					_compare(page, "按「%s」" % t, was, _anchors())
				break

func _cells(page: String, depth: int) -> void:
	await _steps(page, depth)
	for i in mini(_list("cell").size(), 6):
		var cells := _list("cell")
		if i >= cells.size():
			return
		var was := _anchors()
		var t := _name(cells[i])
		var on := _on()
		cells[i].pressed.emit()
		await _settle()
		while UI._modals.size() > depth:
			UI.close_modal()
			await wait(0.2)
		if UI._modals.size() < depth:
			return
		# 点格子换了页签的，等同换页，只核对外框与页签
		_compare(page, "格子「%s」" % t, was, _anchors(), _on() != on)

func _ready() -> void:
	delay = 0.4
	await ready_up()
	await rich(12, 4)
	for i in 3:
		await G.req("recruit.draw", {"count": 10}, true)
	await G.req("dev.grant", {}, true)
	await G.req("dev.troops", {"tier": 1, "count": 3000}, true)
	await enlist()
	UI.close_all()
	var p: Node = main.panels
	var h: String = G.sorted_heroes()[0]
	var part := arg("part")
	var pages := {
		"行囊": func(): p.bag.open(), "行囊杂项": func(): p.bag.open("misc"), "商城": func(): p.mall.open(), "日常": func(): p.daily(), "活动": func(): p.fest.open(),
		"邮件": func(): p.mail(), "聊天": func(): await p.chat(), "榜单": func(): await p.ranks(), "战报": func(): p.reports(), "设置": func(): p.more(),
		"武将详情": func(): p.hero(h), "学习战法": func(): p._learn(h, 0), "天赋": func(): p._talents(h, false), "羁绊": func(): p.bonds(), "编队": func(): p.team("1"),
		"兵营": func(): p.barracks(), "骑兵营": func(): p.barracks("horse"), "晋升": func(): p.barracks("shield", "promote"), "训练队列": func(): p.barracks("", "queue"), "伤兵": func(): p.barracks("", "heal"), "兵营详情": func(): p.corps.about("stable"), "太史院": func(): p.academy.open(), "军械打造": func(): p.armory.open("make"), "军械库": func(): p.armory.open("store"),
		"主城": func(): p.building("keep"), "城墙": func(): p.building("wall"), "农田": func(): p.building("farm"), "加速": func():
			await G.req("dev.grant", {}, true)
			await G.req("city.upgrade", {"building": "farm"}, true)
			p.haste.gifts(),
		"同盟": func(): await p.alliance(), "天下大势": func(): await p.trend.open(), "推演": func(): p.lab.open("1"), "战力": func(): main.power.open()}
	var i := 0
	for k in pages:
		i += 1
		if part != "" and i % 3 != int(part):
			continue
		await check(k, pages[k])
	if part in ["", "2"]:
		for s in ["heroes", "recruit", "campaign"]:
			await main.go(s)
			await wait(0.9)
			await check("页-" + s, func(): pass)
		await main.go("world")
		await wait(4.5)
		await check("搜索", func(): main.screen._seek())
	print("STILL %d 处位移，比较 %d 次" % [bad.size(), seen])
	get_tree().quit(1 if bad.size() else 0)
