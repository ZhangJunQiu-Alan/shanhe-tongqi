class_name Crest
## 兵种各级的样子：画像、小卒甲色、军旗与背旗。
## 三档：一至四级素甲，五至八级玄甲或亮钢，九、十级鎏金；弓兵与骑射手为亮色，余者为玄色。

## 画像：自第几级起换哪一张
const LOOKS := {
	"shield": {1: "shield_1", 3: "shield_3", 5: "shield_5b", 7: "shield_5a", 9: "shield_8b", 10: "shield_8a"},
	"spear": {1: "spear_1", 3: "spear_3", 5: "spear_5b", 7: "spear_5a", 9: "spear_8b", 10: "spear_8a"},
	"horse": {1: "horse_1", 3: "horse_3", 5: "horse_5b", 7: "horse_5a", 9: "horse_8a"},
	"horsebow": {1: "horsebow_1", 4: "horsebow_4", 8: "horse_8b"},
	"bow": {1: "bow_1", 3: "bow_3", 5: "bow_5b", 8: "bow_8b"},
	"crossbow": {1: "crossbow_1", 4: "bow_5a", 8: "bow_8a"},
	"cart": {1: "cart_1", 4: "cart_4", 8: "cart_8"},
	"ram": {1: "ram_1", 4: "ram_4", 8: "ram_8"},
	"catapult": {1: "catapult_1", 4: "catapult_4", 8: "catapult_8"}}
const RIDERS := ["horse", "horsebow"]
const ARCHERS := ["bow", "crossbow", "horsebow", "catapult"]
const ENGINES := ["cart", "ram", "catapult"]
## 没有专属素材之处，借用相近的一种
const KIN := {"crossbow": "bow", "horsebow": "horse", "cart": "shield", "ram": "shield", "catapult": "shield"}

static func kin(troop: String) -> String:
	return KIN.get(troop, troop)

static func tier(rank: int) -> int:
	return 2 if rank >= 9 else 1 if rank >= 5 else 0

static func path(troop: String, rank: int) -> String:
	var name_ := ""
	for k in LOOKS[troop]:
		if rank >= k:
			name_ = LOOKS[troop][k]
	return "res://art/corps/%s.png" % name_

static func portrait(troop: String, rank: int) -> Texture2D:
	return UI.tex(path(troop, rank))

static func _light(troop: String) -> bool:
	return troop in ["bow", "horsebow"]

## 甲色编号，见 shaders/crest.gdshaderinc。
static func look(troop: String, rank: int) -> int:
	var t := tier(rank)
	return 0 if t == 0 or troop in ENGINES else (t - 1) * 2 + (2 if _light(troop) else 1) + (4 if troop in RIDERS else 0)

## 加在实例颜色的透明度上；着色器须先以 crest_look 取出。leftward：画中马头朝左。
static func mark(troop: String, rank: int, leftward := false) -> float:
	var k := look(troop, rank)
	return (k + (4 if leftward and k > 4 else 0)) * 4.0

## 图集里军旗的名字：素旗 base，二档 base2 细金缘，三档 base3 阔金缘；高随档略增。
static func flag(base: String, rank: int) -> String:
	return base + ["", "2", "3"][tier(rank)]

static func flag_high(rank: int) -> float:
	return [1.0, 1.1, 1.25][tier(rank)]

## 第 i 名小卒的背旗：无则为空。二档每五人一面，三档每三人一面；重甲用长幡，轻装与骑兵用尖旗；三档加金缘。
static func back(troop: String, rank: int, i: int) -> String:
	var t := tier(rank)
	if t == 0 or troop in ENGINES or i % (5 if t == 1 else 3) != 1:
		return ""
	return ("back_b" if _light(troop) or troop in RIDERS else "back_a") + ("3" if t == 2 else "")
