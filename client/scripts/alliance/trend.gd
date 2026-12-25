extends Node
## 天下大势：全区同进的长线目标，与每周武勋。
var main
var tier := 1
var data := {}

func load_() -> bool:
	var d = await G.req("trend.list", {}, true)
	if d == null:
		return false
	data = d
	tier = int(d.tier)
	return true

const UNIT := {"gathers": "全区采集", "camps": "击败野怪", "cities": "同盟占领城池", "gates": "同盟占领关隘", "kills": "全区杀敌", "gathersHigh": "高级采集", "great": "攻下四档城池", "throne": "攻下天衡"}

func open() -> void:
	if not await load_():
		return
	UI.page("天下大势", "p_trend", _build, 0.16)

func _build(b: Node) -> void:
	b.add_child(UI.label("天下大势由全区共同推进，依次解锁。达成目标全区可领奖励，部分阶段会提前开放高档城池。当前可攻打 %d 档以下城关。" % tier, 28, UI.DIM, true))
	for i in data.rows.size():
		var x: Dictionary = data.rows[i]
		var c: Dictionary = G.cfg.trends[i]
		var now: bool = i == int(data.index)
		var done = x.done
		var ok: bool = done != null and done.ok
		var v := UI.card(b, UI.BRONZE if now else UI.GREEN if ok else UI.EDGE)
		var h := UI.row(v, 18)
		var seal := UI.icon("quality", 88)
		seal.get_child(0).text = "成" if ok else "未达成" if done != null else str(i + 1)
		seal.modulate = Color("d8a04a") if now or ok else Color("8d8778")
		h.add_child(seal)
		var t := UI.col(h, 4)
		t.add_child(UI.title(c.name, 38, Color("f3dfae") if now or done != null else UI.DIM))
		t.add_child(UI.label(c.intro, 27, UI.DIM, true))
		if now:
			t.add_child(UI.label("%s  %s / %s" % [UNIT[c.metric], UI.num(x.value), UI.num(x.goal)], 28, UI.BRONZE))
			t.add_child(UI.bar(float(x.value), float(x.goal), 14))
			t.add_child(UI.countdown(float(x.end) - G.ms(86400 * 7), x.end, "期限 "))
		elif done == null:
			t.add_child(UI.label("%s达 %s" % [UNIT[c.metric], UI.num(x.goal)], 27, UI.DIM))
		if int(c.opens):
			t.add_child(UI.label("达成后开放 %d 档城关" % int(c.opens), 27, UI.GREEN))
		v.add_child(UI.amounts(c.rewards))
		if ok:
			v.add_child(UI.button("已领" if x.claimed else "领取", func():
				var d = await G.req("trend.claim", {"id": x.id})
				if d != null:
					UI.reward_toast(d.rewards)
					await load_()
					UI.refresh_modal(true), true, not x.claimed))
	b.add_child(UI.button("天下大事", main.panels.chronicle))

## 武勋：与人交战即得，胜败皆计，每周结算。
func valor(b: Node) -> void:
	var p := G.player
	var now := int(p.weekly.get("valor", 0))
	var got := int(p.get("valorClaimed", 0))
	var list: Array = G.cfg.war.valor
	var v := UI.card(b, UI.BRONZE)
	var h := UI.row(v)
	h.add_child(UI.title("本周武勋", 38))
	UI.spacer(h)
	h.add_child(UI.title(UI.num(now), 44, Color("f0cf8c")))
	v.add_child(UI.label("与其他玩家交战，按杀敌与战损结算武勋，战败也可获得。", 27, UI.DIM, true))
	if got >= list.size():
		v.add_child(UI.label("本周武勋已领完。", 28, UI.GREEN))
		return
	var x: Dictionary = list[got]
	v.add_child(UI.bar(mini(now, int(x.need)), float(x.need), 14))
	var r := UI.row(v)
	r.add_child(UI.label("第 %d 档 · %s" % [got + 1, UI.num(x.need)], 28))
	UI.spacer(r)
	v.add_child(UI.amounts(x.rewards))
	r.add_child(UI.button("领取", func(): await main.panels.ledger._claim("valor.claim", {}), true, now >= int(x.need)))

func ready() -> bool:
	var got := int(G.player.get("valorClaimed", 0))
	return got < G.cfg.war.valor.size() and int(G.player.weekly.get("valor", 0)) >= int(G.cfg.war.valor[got].need)
