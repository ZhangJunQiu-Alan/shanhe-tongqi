class_name Voice
## 名将开口：登场、临阵出招与得胜。音频由 art/voice.py 依此表与译文合成，存于 audio/voice/<语言>/。
## 登场一句取自武将本身的题词（heroes.line）。

const LINES := {
	"h1": {"cast": "令旗所指，三军同去！", "again": "军令已下，不必再问！", "win": "赢了就清点粮草，明日还有路要走。"},
	"h4": {"cast": "关某一人一刀，足矣！", "again": "看刀！", "win": "刀收了。替我给家兄报个平安。"},
	"h6": {"cast": "再杀一个来回！", "again": "跟住我的枪！", "win": "人都在吗？在，就好。"},
	"h7": {"cast": "石阵已成，请君入内。", "again": "风，该起了。", "win": "侥幸而已，不可再用此计。"},
	"h8": {"cast": "风起东南，点火！", "again": "烧尽连营！", "win": "这一曲，总算没有弹错。"},
	"h14": {"cast": "谁敢接我这一戟！", "again": "滚开！", "win": "就这些人？不够我热身。"},
	"h25": {"cast": "三列轮射，不许停火！", "again": "下一列，上前！", "win": "旧时代，到今天为止。"},
	"h26": {"cast": "伙伴们，随我冲锋！", "again": "跟上我的马！", "win": "地图不够用了，再画一张。"},
	"h27": {"cast": "骰子已经掷下，渡河！", "again": "军团，向前！", "win": "把今天写下来，用最短的句子。"},
	"h28": {"cast": "集中火炮，轰开中央！", "again": "炮兵，放！", "win": "胜利属于走得最快的人。"},
	"h30": {"cast": "两翼合拢，一个不放！", "again": "合围！", "win": "雪山都翻过来了，这点路算什么。"},
	"h37": {"cast": "等了这么久，该收网了。", "again": "你急了。", "win": "不急着庆功，先看看谁在笑。"},
	"h73": {"cast": "苍狼的子孙，合围！", "again": "放开缰绳，射！", "win": "把箭捡回来，每一支都算数。"}}

static func path(hero: String, what: String) -> String:
	return "voice/%s/%s_%s" % ["en" if Lang.en else "zh", hero, what]

static func text(hero: String, what: String) -> String:
	return LINES.get(hero, {}).get(what, "")

## 开口说一句；没有这位武将的录音便静默。
static func say(hero: String, what: String, db := 0.0) -> void:
	if LINES.has(hero):
		Sfx.voice(path(hero, what), db)
