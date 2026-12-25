extends "res://dev/tour.gd"
## 性能体检：逐页记录进页耗时、最长一帧、脚本与渲染耗时、绘制次数、显存，以及数据刷新、拖图的代价。不打进安装包。
var vp: RID
var _long := 0.0
var _prev := 0

func _process(_d: float) -> void:
	var t := Time.get_ticks_usec()
	_long = maxf(_long, (t - _prev) / 1000.0)
	_prev = t

var _from := 0

func _mb(k: int) -> float:
	return Performance.get_monitor(k) / 1048576.0

func _frames(name_: String, each := Callable(), count := 90) -> void:
	var cpu := 0.0
	var gpu := 0.0
	var step := 0.0
	var draws := 0.0
	var span := Time.get_ticks_usec()
	for i in count:
		if each.is_valid():
			each.call()
		await get_tree().process_frame
		_from = Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw
		step += (Time.get_ticks_usec() - _from) / 1000.0
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	span = Time.get_ticks_usec() - span
	print("PERF %-16s 帧 %5.1fms 脚本 %5.2f 渲染CPU %5.2f GPU %5.2f 绘制 %4d 显存 %6.0fMB 贴图 %6.0fMB 内存 %5.0fMB 节点 %d" % [name_, span / 1000.0 / count, step / count, cpu / count, gpu / count, draws / count, _mb(Performance.RENDER_VIDEO_MEM_USED), _mb(Performance.RENDER_TEXTURE_MEM_USED), _mb(Performance.MEMORY_STATIC), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])

func _time(name_: String, f: Callable) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_long = 0.0
	var t := Time.get_ticks_usec()
	await f.call()
	var own := (Time.get_ticks_usec() - t) / 1000.0
	for i in 12:
		await get_tree().process_frame
	print("STEP %-16s 用时 %6.1fms 最长一帧 %6.1fms" % [name_, own, _long])

func _ready() -> void:
	vp = get_viewport().get_viewport_rid()
	print("BOOT 到登录页 %d ms" % Time.get_ticks_msec())
	var t0 := Time.get_ticks_msec()
	await ready_up()
	print("BOOT 登录到进城 %d ms" % (Time.get_ticks_msec() - t0))
	RenderingServer.viewport_set_measure_render_time(vp, true)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await rich(10, 3)
	await enlist()
	for i in int(arg("draws", "12")):
		await G.req("recruit.draw", {"count": 10}, true)
	await wait(1.0)
	UI.close_all()
	await wait(1.0)
	print("将 %d 位" % G.player.heroes.size())
	await _frames("城池")
	for t in ["heroes", "recruit", "campaign", "world", "city", "heroes", "world"]:
		await _time("进 " + t, main.go.bind(t))
		await wait(0.8)
		UI.close_all()
		await _frames(t)
		await _time("刷新 " + t, func(): G.player_changed.emit())
	var w = main.screen
	var old: bool = w.get("land") == null # 改版前须逐帧要求重画
	w._center(G.player.home)
	await wait(1.0)
	await _frames("天下·拖动", func():
		w.cam.x += 9
		if old:
			w.canvas.queue_redraw())
	w.zoom = 0.55
	await _frames("天下·拉远拖动", func():
		w.cam.y += 9
		if old:
			w.canvas.queue_redraw())
	await main.go("heroes")
	main.screen.tab = "codex"
	await _time("图鉴", func(): main.screen.refresh())
	await _frames("图鉴")
	await _time("图鉴再开", func(): main.screen.refresh())
	await main.go("city")
	await _frames("回城")
	print("DONE")
	get_tree().quit()
