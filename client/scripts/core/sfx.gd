extends Node
## 音频总管：分总线、随机微变调、配乐淡入淡出、轻震动。设置存本机。

const SAVE := "user://settings.cfg"
var volume := {"bgm": 0.7, "sfx": 0.9, "voice": 1.0}
var haptic := true
var guide := true
var herald := true
var pace := 1.0 ## 上次所选的战斗倍速
var show := 1 ## 战法特写：0 每战皆全幅，1 每将每日一次，2 只用短幅
var _pool: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _track := ""
var _cache := {}
var _last := {}
var _amb: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _duck: AudioEffectAmplify
var _ducking: Tween
var _fade: Tween

func _ready() -> void:
	var f := ConfigFile.new()
	f.load(SAVE)
	for k in volume:
		volume[k] = f.get_value("audio", k, volume[k])
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, k)
	haptic = f.get_value("audio", "haptic", true)
	guide = f.get_value("audio", "guide", true)
	herald = f.get_value("audio", "herald", true)
	pace = f.get_value("battle", "pace", 1.0)
	show = f.get_value("battle", "show", 1)
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "sfx"
		add_child(p)
		_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "bgm"
		add_child(m)
		_music.append(m)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "voice"
	add_child(_voice)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "sfx"
	add_child(_amb)
	_duck = AudioEffectAmplify.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("bgm"), _duck)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	_apply()

func _apply() -> void:
	for k in volume:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(k), linear_to_db(maxf(volume[k], 0.0001)))

func set_volume(k: String, v: float) -> void:
	volume[k] = v
	_apply()
	save()

func save() -> void:
	var f := ConfigFile.new()
	for k in volume:
		f.set_value("audio", k, volume[k])
	f.set_value("audio", "haptic", haptic)
	f.set_value("audio", "guide", guide)
	f.set_value("audio", "herald", herald)
	f.set_value("battle", "pace", pace)
	f.set_value("battle", "show", show)
	f.save(SAVE)

func _stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := "res://audio/%s.wav" % id
		if not ResourceLoader.exists(path):
			path = "res://audio/%s.ogg" % id
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]

func ready_up(id: String) -> void:
	_pick(id)

## 同名音效若有 _1、_2… 多个版本，随机取一且不连着重复。
func _pick(id: String) -> AudioStream:
	var one := _stream(id)
	if one != null:
		return one
	var n := 0
	while _stream("%s_%d" % [id, n + 1]) != null:
		n += 1
	if n == 0:
		return null
	var k := randi_range(1, n)
	if n > 1 and k == _last.get(id, 0):
		k = k % n + 1
	_last[id] = k
	return _stream("%s_%d" % [id, k])

func play(id: String, vary := 0.04, db := 0.0) -> void:
	var s := _pick(id)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = db - 3.0
			p.pitch_scale = randf_range(1 - vary, 1 + vary)
			p.play()
			return

## 人声：同时只有一人开口，说话时压低配乐。
func voice(id: String, db := 0.0) -> void:
	var s := _stream(id)
	if s == null or volume.voice <= 0.01:
		return
	if _fade != null:
		_fade.kill()
	_voice.stream = s
	_voice.volume_db = db
	_voice.play()
	duck(s.get_length())

## 剧情跳过或指引收起时，话也停下。
func hush() -> void:
	if _voice.playing:
		_fade = create_tween()
		_fade.tween_property(_voice, "volume_db", -40.0, 0.15)
		_fade.tween_callback(_voice.stop)
		duck(0.0)

## 环境声：铺在配乐之下循环，空串为停。
func ambience(id: String, db := -6.0) -> void:
	if not is_inside_tree():
		return
	var s := _stream(id) if id != "" else null
	var t := create_tween()
	if s == null:
		t.tween_property(_amb, "volume_db", -50.0, 0.8)
		t.tween_callback(_amb.stop)
		return
	_loop(s)
	_amb.stream = s
	_amb.volume_db = -40
	_amb.play()
	t.tween_property(_amb, "volume_db", db, 1.0)

## 大招时压低配乐，给打击声让路。
func duck(hold: float) -> void:
	if _ducking != null:
		_ducking.kill()
	var t := create_tween()
	_ducking = t
	t.tween_property(_duck, "volume_db", -9.0, 0.08)
	t.tween_interval(hold)
	t.tween_property(_duck, "volume_db", 0.0, 0.7)

func _loop(s: AudioStream) -> void:
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	elif s is AudioStreamOggVorbis:
		s.loop = true

func music(id: String, fade := 1.6) -> void:
	if id == _track or not is_inside_tree():
		return
	_track = id
	var s := _stream(id)
	_loop(s)
	_music.reverse()
	var into := _music[0]
	var out := _music[1]
	into.stream = s
	into.volume_db = -50
	into.play()
	var t := create_tween().set_parallel()
	t.tween_property(into, "volume_db", 0.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(out, "volume_db", -50.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(out.stop)

func buzz(ms := 18) -> void:
	if haptic:
		Input.vibrate_handheld(ms)
