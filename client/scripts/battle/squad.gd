class_name Squad extends Control
## 一队士卒的号令：进退、冲锋、受创、减员、溃散。画面统由 Army 合批绘制。position 为阵心，兵卒循之而动。

var troop := "spear":
	set(v):
		troop = v
		far = v in Crest.ARCHERS
		rider = v in Crest.RIDERS
		engine = v in Crest.ENGINES
var far := false ## 远射，不近身
var rider := false
var engine := false
var foe := false
var rank := 1
var acting := false
var clash := false ## 已冲入敌阵，近身搏杀
var turned := false ## 拨马回阵
var cheer := false
var home := Vector2.ZERO
var push := Vector2.ZERO ## 被冲退的余势，自行散去
var full := 0 ## 满员人数
var due := [] ## 待倒下者的时刻
var routed := false
var hit_at := -99.0
var hard := false
var loose_at := -99.0
var next_fall := 0.0
var next_volley := 0.0
var files := [] ## 每列自前而后的士卒
var army: Army
var poles: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _tween: Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func count() -> int:
	var n := 0
	for f in files:
		n += f.size()
	return n

## 按剩余兵力减员（略放缓，残局不致太空），前排先倒，后排补上；全军覆没则半数倒下，余者弃阵而逃。
func thin(left: float, most: float) -> void:
	if routed:
		return
	var have := count() - due.size()
	var n := ceili(full * pow(left / maxf(most, 1), 0.8)) if left > 0 else 0
	if n == 0 and have > 0:
		n = have / 2
		get_tree().create_timer(0.3 / army.speed).timeout.connect(flee)
	for i in have - n:
		due.append(army.clock + i * 0.045)

func hit(strong: bool) -> void:
	hit_at = army.clock
	hard = strong
	push += Vector2(0, (-1 if foe else 1) * (62 if strong else 34))

func loose() -> void:
	loose_at = army.clock

func flee() -> void:
	if not routed:
		routed = true
		army.scatter(self)

func go(to: Vector2, time: float, trans := Tween.TRANS_QUAD, ease_ := Tween.EASE_IN_OUT) -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "position", to, time).set_trans(trans).set_ease(ease_)
	return _tween
