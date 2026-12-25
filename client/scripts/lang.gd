extends Node
## 语言。界面与配置一律以中文为键；英文由字典与模板在显示时替换，故玩法代码无需关心语言。

class Book extends Translation:
	## 整句直译、模板（含 {0} 占位）匹配、按标点拆分，依次尝试。
	var words := {}
	var rules := {}
	var seen := {}
	var han := RegEx.create_from_string("[\u3400-\u9fff]")
	var gap := RegEx.create_from_string("\\{(\\d)\\}")

	func fill(d: Dictionary) -> void:
		for k in d:
			if not gap.search(k):
				words[k] = d[k]
				continue
			# 模板按最长的固定片段归类，只对含该片段的句子尝试
			var parts := gap.sub(k, "\u0001", true).split("\u0001")
			var key := ""
			var pattern := "^(?s)"
			var order := []
			for m in gap.search_all(k):
				order.append(int(m.get_string(1)))
			for i in parts.size():
				if parts[i].strip_edges().length() > key.length():
					key = parts[i].strip_edges()
				pattern += _escape(parts[i]) + ("(.*?)" if i < parts.size() - 1 else "$")
			if key != "":
				if not rules.has(key):
					rules[key] = []
				rules[key].append([RegEx.create_from_string(pattern), d[k], order, "".join(parts).length() * 10 + order.size()])
		seen.clear()

	func _escape(s: String) -> String:
		var out := ""
		for c in s:
			out += ("\\" + c) if c in "\\^$.|?*+()[]{}" else c
		return out

	func _get_message(source: StringName, _context: StringName) -> StringName:
		return say(source)

	func say(s: String) -> String:
		if words.has(s):
			return words[s]
		if not han.search(s):
			return s
		if not seen.has(s):
			if seen.size() > 6000:
				seen.clear()
			seen[s] = _build(s)
		return seen[s]

	## 候选依次为：由具体到宽泛的模板、去掉首尾数字符号后的整句、按标点拆分；
	## 取第一个译尽的，都译不尽则取残留最少者。
	func _build(s: String) -> String:
		var best := s
		var left := han.search_all(s).size()
		var lead := 0
		while lead < s.length() and not han.search(s[lead]):
			lead += 1
		var tail := s.length()
		while tail > lead and not han.search(s[tail - 1]):
			tail -= 1
		var core := s.substr(lead, tail - lead)
		var fits := []
		for key in rules:
			if s.contains(key):
				for r in rules[key]:
					fits.append(r)
		fits.sort_custom(func(x, y): return x[3] > y[3])
		for r in fits:
			var m: RegExMatch = r[0].search(s)
			if m == null:
				continue
			var out: String = r[1]
			for i in r[2].size():
				out = out.replace("{%d}" % r[2][i], say(m.get_string(i + 1)))
			# 有空缺的匹配多半是套错了模板，只作备选
			var rest := han.search_all(out).size() + (1 if "" in m.strings else 0)
			if rest == 0:
				return out
			if rest < left:
				best = out
				left = rest
		if core != s and words.has(core) and core.length() > 1:
			return s.left(lead) + words[core] + s.substr(tail)
		for cut in ["\n", "    ", "  ", " · ", "。", "；", "，", "、", " "]:
			if s.contains(cut):
				var joint: String = {"。": ". ", "；": "; ", "，": ", ", "、": ", "}.get(cut, cut)
				var bits := PackedStringArray()
				for x in s.split(cut):
					bits.append(say(x))
				var out := joint.join(bits).strip_edges(false, true)
				if han.search_all(out).size() < left:
					return out
				break
		if core != s and core != "":
			var said := say(core)
			if han.search_all(said).size() < left:
				return s.left(lead) + said + s.substr(tail)
		return best

const SAVE := "user://lang.cfg"
var book := Book.new()
var en := false

func _enter_tree() -> void:
	book.locale = "en"
	TranslationServer.add_translation(book)
	var f := ConfigFile.new()
	f.load(SAVE)
	var want: String = f.get_value("ui", "lang", "zh" if OS.get_locale_language() == "zh" else "en")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			want = a.trim_prefix("--lang=")
	use(want, false)

## 引擎收尾时脚本先于翻译表销毁，会崩溃，故先行摘除。
func _exit_tree() -> void:
	TranslationServer.remove_translation(book)
	book = null

func use(code: String, keep := true) -> void:
	en = code == "en"
	# 译本只在用英文时才读，中文启动更快
	if en and book.words.is_empty():
		var file := FileAccess.get_file_as_string("res://lang.json")
		if file != "":
			book.fill(JSON.parse_string(file).en)
	TranslationServer.set_locale(code)
	if keep:
		var f := ConfigFile.new()
		f.set_value("ui", "lang", code)
		f.save(SAVE)

## 画布上直接绘字、以及需要先量宽度的地方用它。
func say(s: String) -> String:
	return book.say(s) if en else s
