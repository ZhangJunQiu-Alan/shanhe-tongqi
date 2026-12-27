extends "page.gd"
## 同盟任务：个人与全盟共享，各分每日、每周、赛季。奖励待定者只计进度。

const PAGES := {"donate": "donate", "help": "help", "hunt": "hunt", "boss": "boss", "study": "tech"}
const MILITARY := {"townDonate": "cities", "garrison": "cities", "capture": "cities",
	"build": "land", "rally": "war", "defend": "war", "kill": "war"}

var data := {}
var scope := "personal"
var period := "daily"

const ICONS := {"donate": "i_donate", "help": "i_help", "hunt": "i_hunt", "boss": "i_boss", "study": "i_tech",
	"townDonate": "i_build", "build": "i_build", "garrison": "i_keep", "capture": "i_flag",
	"rally": "i_flag", "defend": "i_keep", "kill": "i_boss"}

var window: Control
var _claiming := false

func load_data() -> bool:
	var id = G.player.allianceId
	var d = await guild.request("alliance.tasks")
	if d == null or G.player.allianceId != id:
		return false
	data = d
	return true

func claimable() -> int:
	var n := 0
	for group in data.values():
		if not group is Dictionary:
			continue
		for list in group.values():
			if list is Array:
				n += list.filter(_claimable).size()
	return n

func open() -> void:
	window = await load_page("同盟任务", build, load_data, true)

func build(b: Node) -> void:
	var scopes := GuildLook.segments(b, [["personal", "个人任务"], ["shared", "同盟任务"]], scope, _select.bind(true, b))
	for button in scopes.get_children():
		button.custom_minimum_size.y = 88
	var periods := GuildLook.segments(b, [["daily", "每日"], ["weekly", "每周"], ["season", "赛季"]], period, _select.bind(false, b))
	for button in periods.get_children():
		button.custom_minimum_size.y = 64
		button.add_theme_font_size_override("font_size", 30)

	var list: Array = data.get(scope, {}).get(period, []).duplicate()
	var ready := list.filter(_claimable)
	var modal := UI.modal_of(b)
	if ready.size() > 1 or modal.has_meta("foot"):
		var footer := UI.foot(b, 136)
		footer.get_parent().visible = ready.size() > 1
		if ready.size() > 1:
			var all := GuildLook.button("一键领取", _claim.bind(ready, scope, period, modal), "btn_red", Vector2(0, 88), 36)
			all.disabled = _claiming
			footer.add_child(all)
	if list.is_empty():
		GuildLook.empty(b, "暂无任务", "i_tasks", "赛季任务可在同盟任务中查看" if scope == "personal" and period == "season" else "")
		return

	var completed := list.filter(func(x): return int(x.value) >= int(x.target)).size()
	var key := "guild.tasks.%s.%s.%s" % [G.player.allianceId, scope, period]
	var summary := UI.row(GuildLook.card(b, 24, 12), 16)
	summary.add_child(GuildLook.caption("已完成", 28, GuildLook.IVORY))
	summary.add_child(UI.wide(GuildLook.progress(completed, list.size(), 14, key + ".bar")))
	summary.add_child(GuildLook.number(GuildLook.caption("", 29, GuildLook.AMBER), completed, key + ".count"))
	summary.add_child(GuildLook.caption("/ %d" % list.size(), 28, GuildLook.MUTED))

	for x in ready:
		_task(b, x, key, modal)
	for x in list:
		if not x.claimed and not _claimable(x):
			_task(b, x, key, modal)
	for x in list:
		if x.claimed:
			_task(b, x, key, modal)

func _select(key: String, change_scope: bool, body: Control) -> void:
	if key == (scope if change_scope else period):
		return
	if change_scope:
		scope = key
	else:
		period = key
	UI.refresh_modal(true)
	body.modulate.a = 0.65
	body.create_tween().tween_property(body, "modulate:a", 1.0, 0.16)

func _claimable(x: Dictionary) -> bool:
	return int(x.value) >= int(x.target) and x.rewards != null and not x.claimed

func _task(parent: Node, x: Dictionary, key: String, modal: Control) -> void:
	var card := GuildLook.card(parent, 24, 18)
	var row := UI.row(card, 18)
	row.add_child(GuildLook.icon(ICONS.get(x.metric, "i_tasks"), 100, "令"))
	var box := UI.col(row, 6)
	box.add_child(line(x.name, GuildLook.IVORY, 32))
	var value := mini(int(x.value), int(x.target))
	var done := value >= int(x.target)
	var meter := UI.row(box, 12)
	meter.add_child(UI.wide(GuildLook.progress(value, int(x.target), 14, key + "." + str(x.id))))
	var count := GuildLook.number(GuildLook.caption("", 28, GuildLook.GREEN if done else GuildLook.BRONZE), value, key + "." + str(x.id) + ".value")
	meter.add_child(count)
	meter.add_child(GuildLook.caption("/" + UI.num(x.target), 28, GuildLook.MUTED))
	if x.rewards == null:
		box.add_child(line("奖励待定", GuildLook.MUTED, 26))
	else:
		box.add_child(UI.amounts(x.rewards))

	var action: Control
	if x.claimed:
		card.modulate = Color(0.8, 0.77, 0.72)
		var claimed := UI.row(row, 4)
		claimed.alignment = BoxContainer.ALIGNMENT_CENTER
		claimed.add_child(GuildLook.icon("g_check", 40, "✓"))
		claimed.add_child(GuildLook.caption("已领取", 28, GuildLook.GREEN))
		action = claimed
	elif _claimable(x):
		var claim := GuildLook.button("领取", _claim.bind([x], scope, period, modal), "btn_red", Vector2(176, 88), 34)
		claim.disabled = _claiming
		action = claim
	elif not done and (PAGES.has(x.metric) or MILITARY.has(x.metric)):
		action = GuildLook.button("前往", _forward.bind(x.metric), "btn_dark", Vector2(176, 88), 34)
	else:
		action = UI.mid(GuildLook.caption("已完成" if done else "未完成", 28, GuildLook.MUTED))
	action.custom_minimum_size = Vector2(176, 88)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if action.get_parent() == null:
		row.add_child(action)

func _claim(entries: Array, scope_: String, period_: String, modal: Control) -> void:
	if _claiming:
		return
	_claiming = true
	var rewards := {}
	var failed := false
	for entry in entries:
		if not is_instance_valid(modal) or UI.top_modal() != modal:
			break
		var task := G.find(data.get(scope_, {}).get(period_, []), entry.id)
		if task.is_empty() or not _claimable(task):
			failed = true
			break
		var result = await guild.request("alliance.claim", {"scope": scope_, "period": period_, "id": entry.id})
		if result == null:
			failed = true
			break
		var current := G.find(data.get(scope_, {}).get(period_, []), entry.id)
		if not current.is_empty():
			current.claimed = true
		for item in result.get("rewards", {}):
			rewards[item] = int(rewards.get(item, 0)) + int(result.rewards[item])
	if not rewards.is_empty():
		UI.reward_toast(rewards)
	if failed and entries.size() > 1:
		UI.toast("部分任务未领取，请重试")
	if is_instance_valid(modal) and UI.top_modal() == modal:
		await load_data()
	_claiming = false
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal(true)

func _forward(metric: String) -> void:
	if PAGES.has(metric):
		await guild.pages[PAGES[metric]].open()
	else:
		await guild.open(MILITARY[metric])
