extends Node
## 各项巡览的底子：等候、截图、取参数。不打进安装包。
var main
var out := ""
var n := 0
var numbered := false ## 截图名前冠以序号
var delay := 0.0 ## 每次 shot 前的停顿

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func snap(name_: String) -> void:
	RenderingServer.force_draw(false)
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out, "%02d-" % n if numbered else "", name_])
	print("SHOT ", name_)

func shot(name_: String, t := -1.0) -> void:
	await wait(delay if t < 0 else t)
	snap(name_)

func has(flag: String) -> bool:
	return "--" + flag in OS.get_cmdline_user_args()

## --key=值；未给则为 other。
func arg(key: String, other := "") -> String:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--%s=" % key):
			return a.trim_prefix("--%s=" % key)
	return other

## 等到进城；where 为空则任一页皆可。
func ready_up(t := 0.0, where := "", led := false) -> void:
	Sfx.guide = led
	while not G.online or main.current == "" or (where != "" and main.current != where):
		await wait(0.2)
	if not led and not G.player.get("ruined", []).is_empty():
		await G.req("dev.skipChapter", {"chapter": 1}, true)
	if t > 0:
		await wait(t)
		UI.close_all()

## 跳到某章，发 times 份物资。
func rich(chapter: int, times := 1) -> void:
	await G.req("dev.skipChapter", {"chapter": chapter + 1})
	for i in times:
		await G.req("dev.grant")

func enlist() -> void:
	await G.save_team("1", main.panels._best("1", int(G.effect("drill").command)), "wedge")

## 录像时让影片收尾，否则直接退出。
func recording() -> bool:
	return "--write-movie" in OS.get_cmdline_args() or OS.has_feature("movie")
