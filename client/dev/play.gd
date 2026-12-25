extends "res://dev/tour.gd"
## 像真人一样玩：跟指引点按、看完剧情和战斗，记下每一步的时刻、点按次数与每仗时长。不打进安装包。
var began := 0
var taps := 0

func _say(x: String) -> void:
	print("LOG %6.1f 点%d %s" % [(Time.get_ticks_msec() - began) / 1000.0, taps, x])

func _top() -> Node:
	var got: Node = null
	for c in main.get_children():
		if c is Story or c.get("skipping") != null or c.get("results") != null:
			got = c
	return got

func _ready() -> void:
	numbered = true
	while not G.online or main.current == "":
		await wait(0.2)
	began = Time.get_ticks_msec()
	var limit := float(arg("time", "75"))
	var guide
	for c in main.get_children():
		if c.get("LINES") != null:
			guide = c
	var last := ""
	var same := 0
	while Time.get_ticks_msec() - began < limit * 1000:
		await wait(0.8)
		var x := _top()
		if x is Story:
			_say("剧情 %d 句" % x.lines.size())
			snap("story")
			while is_instance_valid(x) and not x.is_queued_for_deletion():
				x._next()
				taps += 1
				await wait(1.2)
			continue
		if x != null and x.get("skipping") != null:
			var t0 := Time.get_ticks_msec()
			var k := 0
			while is_instance_valid(x) and x.log_label.visible:
				await wait(0.5)
				k += 1
				if k % 6 == 0:
					snap("battle")
			_say("战斗 %.1f 秒，%d 回合，倍速 %s" % [(Time.get_ticks_msec() - t0) / 1000.0, x.report.rounds.size(), x.speed])
			await wait(2.5)
			snap("result")
			taps += 1
			x.closed.emit()
			var on: Array = x.more.filter(func(m): return m[2] == ("win" if x.report.result == "win" else "loss"))
			_say("战果 %s，可接 %s" % [x.report.result, on.map(func(m): return m[1])])
			if x.finish.is_valid():
				x.finish.call(on[0][0] if on.size() and G.quest_value(G.quest()) < int(G.quest().target) else "")
			x.queue_free()
			continue
		if x != null:
			await wait(4.0)
			snap("reveal")
			if is_instance_valid(x):
				x._skip = true
		if guide.speaking:
			await wait(1.0)
			snap("guide-%s" % G.quest().get("id", ""))
			guide._hush()
			taps += 1
			continue
		var b = guide.target
		if not is_instance_valid(b):
			same += 1
			if same % 8 == 0:
				_say("等待 %s 屏 %s 弹窗 %s" % [G.quest().get("id", ""), main.current, UI.has_modal()])
				snap("idle")
			continue
		var what: String = G.quest().id + " " + (b.text.replace("\n", "/") if b is Button else str(b))
		if what != last:
			_say(what)
			snap("tap")
		last = what
		taps += 1
		b.pressed.emit()
	_say("止于 %s" % G.quest().get("id", "-"))
	print("DONE")
	get_tree().quit()
