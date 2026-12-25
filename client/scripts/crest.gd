class_name Crest
## 兵种品阶的样子：画像、小卒甲色、军旗与背旗。
## 三档：一至四阶素甲，五至七阶玄甲或亮钢，八阶鎏金；两支 a 重 b 轻。

static func tier(rank: int) -> int:
	return 2 if rank >= 8 else 1 if rank >= 5 else 0

## 已到的最近一档画像；五阶起未择支者按 a。
static func path(troop: String, rank: int, branch := "") -> String:
	var k := "1" if rank < 3 else "3" if rank < 5 else ("5" if rank < 8 else "8") + ("b" if branch == "b" else "a")
	return "res://art/corps/%s_%s.png" % [troop, k]

static func portrait(troop: String, rank: int, branch := "") -> Texture2D:
	return UI.tex(path(troop, rank, branch))

## 甲色编号，见 shaders/crest.gdshaderinc。
static func look(troop: String, rank: int, branch := "") -> int:
	var t := tier(rank)
	return 0 if t == 0 else (t - 1) * 2 + (2 if branch == "b" else 1) + (4 if troop == "horse" else 0)

## 加在实例颜色的透明度上；着色器须先以 crest_look 取出。
static func mark(troop: String, rank: int, branch := "") -> float:
	return look(troop, rank, branch) * 4.0

## 不经着色器时的乘色，只作近似。
static func tint(_troop: String, rank: int, branch := "") -> Color:
	var b := branch == "b"
	match tier(rank):
		1: return Color(1.12, 1.16, 1.24) if b else Color(0.74, 0.77, 0.88)
		2: return Color(1.3, 1.22, 1.02) if b else Color(1.0, 0.86, 0.62)
	return Color.WHITE

## 图集里军旗的名字：素旗 base，二档 base2 细金缘，三档 base3 阔金缘；高随档略增。
static func flag(base: String, rank: int) -> String:
	return base + ["", "2", "3"][tier(rank)]

static func flag_high(rank: int) -> float:
	return [1.0, 1.1, 1.25][tier(rank)]

## 第 i 名小卒的背旗：无则为空。二档每五人一面，三档每三人一面；重甲用长幡，轻装与骑兵用尖旗。
static func back(troop: String, rank: int, branch: String, i: int) -> String:
	var t := tier(rank)
	if t == 0 or i % (5 if t == 1 else 3) != 1:
		return ""
	return "back_b" if branch == "b" or troop == "horse" else "back_a"
