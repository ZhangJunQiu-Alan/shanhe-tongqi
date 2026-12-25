extends Node
## 各类弹窗面板。

var main
var members := {}
var armory
var guild
var expedition
var ledger
var letters
var mailbox
var trend
var lab
var fest
var haste
var academy
var bag
var corps
var mall
var build
var sheet
var squads
var settings
var records
const NUMERALS := ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二", "十三", "十四", "十五", "十六", "十七"]
func chapter(q: Dictionary) -> void:
	UI.modal("第%s章 · %s" % [NUMERALS[int(q.chapter) - 1], q.chapterName], func(b):
		b.add_child(UI.label(G.cfg.questChapters[int(q.chapter) - 1].intro, 38, UI.TEXT, true))
		var todo := PackedStringArray()
		for x in G.cfg.quests:
			if x.chapter == q.chapter:
				todo.append("· " + x.name)
		b.add_child(UI.label("\n".join(todo), 30, UI.DIM, true))
		b.add_child(UI.button("知道了", UI.close_modal, true)), 0.5)

func barracks(what := "", tab := "train") -> void:
	corps.open(what, tab)

func forge() -> void:
	armory.open("make")

## 播放战报，至玩家返回为止。drill 为演武，不计伤亡。
## more 为战果页上接着打的去处：[标识, 字样, 何种胜负时出现（空为皆可）]；返回玩家所选的标识。
func play(report: Dictionary, rewards = {}, drill := false, more := []) -> String:
	var w := G.Waiter.new()
	var b = preload("res://scripts/battle/battle.gd").new()
	b.report = report
	b.rewards = rewards if rewards != null else {}
	b.drill = drill
	b.more = more
	var pick := {"id": ""}
	b.finish = func(id := ""):
		pick.id = id
		w.done.emit(null)
	main.add_child(b)
	await w.done
	return pick.id

func daily_ready() -> bool:
	return ledger.any_ready() or fest.ready()

func daily() -> void:
	ledger.open()

func mail() -> void:
	mailbox.open()

func chat() -> void:
	await letters.open()

func alliance() -> void:
	await guild.open()


# ---- 各处常用的入口，实作在各分区 ----
func building(id: String) -> void:
	build.building(id)

func hero(id: String) -> void:
	sheet.hero(id)

func _talents(id: String, pick: bool) -> void:
	sheet._talents(id, pick)

func _learn(id := "", slot := 0) -> void:
	sheet._learn(id, slot)

func bonds() -> void:
	sheet.bonds()

func team(id: String) -> void:
	squads.team(id)

func _best(id: String, limit: int) -> Array:
	return squads._best(id, limit)

func pick_team(heading: String, action: Callable, field := {}, foe := 0, full := false, rank := 0) -> void:
	await squads.pick_team(heading, action, field, foe, full, rank)

func _account_credentials(binding: bool) -> void:
	settings._account_credentials(binding)

func _erase() -> void:
	settings._erase()

func more() -> void:
	settings.more()

func chronicle() -> void:
	await records.chronicle()

func reports() -> void:
	records.reports()

func _when(at: float) -> String:
	return records._when(at)

func ranks() -> void:
	await records.ranks()

func _ranks(kind: String) -> void:
	await records._ranks(kind)
