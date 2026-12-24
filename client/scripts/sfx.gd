extends Node
## 音频总管：分总线、随机微变调、配乐淡入淡出、轻震动。设置存本机。

const SAVE := "user://settings.cfg"
var volume := {"bgm": 0.7, "sfx": 0.9}
var haptic := true
var guide := true
var _pool: Array[AudioStreamPlayer] = []
var _music: Array[AudioStreamPlayer] = []
var _track := ""
var _cache := {}

func _ready() -> void:
	var f := ConfigFile.new()
	f.load(SAVE)
	for k in volume:
		volume[k] = f.get_value("audio", k, volume[k])
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, k)
	haptic = f.get_value("audio", "haptic", true)
	guide = f.get_value("audio", "guide", true)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "sfx"
		add_child(p)
		_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "bgm"
		add_child(m)
		_music.append(m)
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
	f.save(SAVE)

func _stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := "res://audio/%s.wav" % id
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]

func play(id: String, vary := 0.04) -> void:
	var s := _stream(id)
	if s == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.pitch_scale = randf_range(1 - vary, 1 + vary)
			p.play()
			return

func music(id: String, fade := 1.6) -> void:
	if id == _track:
		return
	_track = id
	var s := _stream(id)
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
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
