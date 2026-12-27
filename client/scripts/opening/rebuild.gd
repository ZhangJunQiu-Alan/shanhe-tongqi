extends RefCounted
## 第一章「重建城池」的带路：看主线走到哪一步、眼前开着什么，便知该亮哪一处、说哪一句。
## 每帧由 ui/guide.gd 来问；所答为 {target 该点的控件, rect 亮处（大于控件时给）, say 台词键}，空字典为不带路。
const FIX := {"q0-1": "keep", "q0-2": "farm", "q0-3": "forest"}
const GOOD := {"q0-1": ["主城已修复", "政令重新通行，可以升级主城"], "q0-2": ["农田已恢复"], "q0-3": ["伐木场已恢复"]}
var main
var free := false ## 玩家选了跳过指引
var _busy := 0.0 ## 正在演一段：余下的秒数，兼作保险，免得卡死
var _lost := 0.0 ## 找不到该点之处已有多久
var _claiming := false
var _hail := "" ## 等修完便报喜的那一步
var _seen := {}

func step(delta: float) -> Dictionary:
	_busy = maxf(_busy - delta, 0)
	var q := G.quest()
	var city = main.screen
	if free or not Sfx.guide or not G.online or q.is_empty() or int(q.chapter) != 1 or main._covered() and not UI.has_modal() or is_instance_valid(main._over):
		_leave(city)
		return {}
	if main.current != "city":
		return {}
	var out := _step(q, city)
	# 该点的地方迟迟不出现，就放开手脚，由玩家照任务条自便
	_lost = 0.0 if out.has("target") or _busy > 0 or city.busy() else _lost + delta
	if _lost > 6.0:
		_leave(city)
		return {}
	return {"say": ""} if out.is_empty() else out # 空档里仍握着全场，免得误点

func _leave(city) -> void:
	if main.current == "city" and is_instance_valid(city) and city.has_method("glow") and city.mat != null:
		city.glow("")
		if city._aim != "":
			city.aim("")

func _step(q: Dictionary, city) -> Dictionary:
	if city.busy() or _busy > 0:
		city.glow("")
		return {"say": ""}
	var ruin: Array = G.player.get("ruined", [])
	var id: String = q.id
	match id:
		"q0-1", "q0-2", "q0-3":
			var b: String = FIX[id]
			if b in ruin:
				_hail = id
				if UI.has_modal():
					return _button("repair")
				return _plate(city, b, b)
			city.aim(b)
			city.glow("")
			if b in city._scars:
				return {}
			if _hail == id:
				_hail = ""
				_busy = 2.6
				var gain: Dictionary = G.effect(b)
				UI.banner(GOOD[id][0], GOOD[id][1] if id == "q0-1" else "%s产量  每小时 %s" % [Lang.say(G.get_cfg("buildings", b).name), UI.num(gain.values()[0])], "level")
				return {}
			if not _done(q):
				var bubble: Control = city.bubbles[b].view
				return {"target": bubble, "say": "reap" if b == "farm" else ""} if bubble.visible else {}
		"q0-4":
			city.aim("")
			city.glow("")
			if not _done(q):
				var k := "wood" if main.hud.tipped.has("food") else "food"
				var cell: Array = main.get_tree().get_nodes_in_group("g_res_" + k)
				return {"target": cell[0], "say": "stock"} if cell.size() else {}
			if not _seen.has(id):
				_seen[id] = true
				_busy = 1.6 # 木材的小牌也让人看上一眼
				return {}
		"q0-5":
			if UI.has_modal():
				var x := _button("close")
				x["say"] = "shelter"
				return x
			if not _done(q):
				return _plate(city, "store", "store")
		"q0-6":
			if not _done(q):
				for j in G.player.queues:
					if j.target == "keep":
						city.aim("keep")
						city.glow("")
						_raise(j)
						return {}
				if UI.has_modal():
					return _button("upgrade")
				return _plate(city, "keep", "raise")
			if not _seen.has(id):
				# 主城落成，全城随之复原，退远了看
				_seen[id] = true
				_busy = 4.2
				city.aim("")
				return {}
		"q0-7":
			city.aim("")
			city.glow("")
			if not UI.has_modal():
				_reward(q)
				return {}
			var x := _button("claim")
			x["say"] = "reward"
			return x
	if _done(q):
		_claim(q)
	return {}

func _done(q: Dictionary) -> bool:
	return G.quest_value(q) >= int(q.target)

func _plate(city, id: String, say: String) -> Dictionary:
	city.aim(id)
	city.glow(id)
	var b: Button = city.plates[id]
	return {"target": b, "rect": city.extent(id), "say": say} if b.visible else {}

## 最上层弹窗里的那个按钮；台词仍是上一句，免得刚开口便被掐断。
func _button(k: String) -> Dictionary:
	var top := UI.top_modal()
	for n in main.get_tree().get_nodes_in_group("g_" + k):
		if n.is_visible_in_tree() and not n.is_queued_for_deletion() and not n.disabled and top.is_ancestor_of(n):
			return {"target": n, "bare": true}
	return {}

## 做完即领，不劳玩家去点任务条。
func _claim(q: Dictionary) -> void:
	if _claiming:
		return
	_claiming = true
	_busy = 6.0
	var d = await G.req("quest.claim", {"questId": q.id}, true)
	if d != null:
		UI.reward_toast(d.rewards)
	_busy = 1.9
	_claiming = false

## 工程摆出来让人看几秒，便由民夫赶完（余工五分钟内本就免费完工）。
func _raise(j: Dictionary) -> void:
	if _seen.has(j.id):
		return
	_seen[j.id] = true
	_busy = 3.6
	await main.get_tree().create_timer(3.4).timeout
	if is_instance_valid(main) and not G.find(G.player.get("queues", []), j.id).is_empty():
		await G.req("queue.finish", {"queueId": j.id}, true)

func _reward(q: Dictionary) -> void:
	UI.modal("第一章完成 · 重建城池", func(b):
		var pic := UI.picture("res://art/scenes/city2_low.jpg", Vector2(0, 240))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		b.add_child(pic)
		b.add_child(UI.label("城池恢复运转，各处建筑重新开放。", 34, UI.TEXT, true))
		b.add_child(UI.label("重建奖励", 28, UI.BRONZE))
		b.add_child(UI.gains(q.rewards))
		b.add_child(UI.label("下一章「初次出征」：招募武将，编成队伍，夺回渡口。", 30, UI.DIM, true))
		b.add_child(UI.button("收下物资", func():
			var modal := UI.top_modal()
			var d = await G.req("quest.claim", {"questId": q.id})
			if d != null:
				UI.close_if(modal, true)
				UI.reward_toast(d.rewards), true)), 0.8)
