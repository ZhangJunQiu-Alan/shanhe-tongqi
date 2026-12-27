extends "page.gd"

const MINE := Color("61dbc9")
const FOE := Color("c68151")
const NEUTRAL := Color("dfc392")
const CENTER := Vector2i(75, 75)
const STRUCTURE_ART := {"hq": "keep", "flag": "flag"}
var _map: TerritoryMap
var _fetching := false

class TerritoryMap extends Control:
	static var _terrain: ImageTexture
	var bounds: Rect2i
	var markers: Array = []
	var plots: ImageTexture
	var wide: int
	var tall: int

	func _ready() -> void:
		clip_contents = true
		resized.connect(queue_redraw)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if _terrain == null or _terrain.get_size() != Vector2(wide, tall):
			var ground := Image.create(wide, tall, false, Image.FORMAT_RGB8)
			for i in G.cfg.map.tiles.size():
				var tile: Dictionary = G.cfg.map.tiles[i]
				var tone: Color = {
					"plain": Color("707347"), "forest": Color("425439"),
					"mountain": Color("6a5f50"), "river": Color("375d6b")
				}.get(tile.terrain, Color("535146"))
				ground.set_pixel(i % wide, i / wide, tone.lightened(clampf((int(tile.level) - 1) * 0.02, 0, 0.16)))
			_terrain = ImageTexture.create_from_image(ground)

	func set_view(area: Rect2i, paint: ImageTexture, sites: Array) -> void:
		bounds = area
		plots = paint
		markers = sites
		queue_redraw()

	func _point(site: Dictionary) -> Vector2:
		var column := float(site.q) + floorf(float(site.r) / 2.0)
		return (Vector2(column, float(site.r)) + Vector2(0.5, 0.5) - Vector2(bounds.position)) * size / Vector2(bounds.size)

	func destination(pos: Vector2) -> Dictionary:
		var nearest := {}
		var radius := 44.0
		for marker in markers:
			var distance := _point(marker.site).distance_to(pos)
			if distance < radius:
				nearest = marker.site
				radius = distance
		if not nearest.is_empty():
			return nearest
		var at := bounds.position + Vector2i((pos / size * Vector2(bounds.size)).floor())
		at = at.clamp(bounds.position, bounds.end - Vector2i.ONE)
		return {"q": at.x - floori(at.y / 2.0), "r": at.y}

	func _draw() -> void:
		if _terrain == null or bounds.size.x <= 0:
			return
		var frame := Rect2(Vector2.ZERO, size)
		draw_texture_rect_region(_terrain, frame, Rect2(bounds))
		if plots != null:
			draw_texture_rect(plots, frame, false)
		for marker in markers:
			var point := _point(marker.site)
			var tone: Color = marker.tone
			if marker.site.kind == "gate":
				var diamond := PackedVector2Array([point - Vector2(0, 14), point + Vector2(14, 0), point + Vector2(0, 14), point - Vector2(14, 0)])
				draw_colored_polygon(diamond, tone)
				diamond.append(diamond[0])
				draw_polyline(diamond, Color("251911"), 3, true)
			else:
				draw_circle(point, 23, Color("271b14"), true, -1, true)
				draw_arc(point, 23, 0, TAU, 32, tone, 4 if marker.own else 2, true)
				if marker.art != null:
					draw_texture_rect(marker.art, Rect2(point - Vector2(24, 24), Vector2(48, 48)), false)
			if marker.own and marker.site.kind == "city":
				var name_: String = marker.site.name
				var width := UI.title_font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
				var at := Vector2(clampf(point.x - width / 2, 4, maxf(4, size.x - width - 4)), clampf(point.y + 47, 30, size.y - 5))
				draw_string_outline(UI.title_font, at, name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color("211912"))
				draw_string(UI.title_font, at, name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, tone)

func build(b: Node) -> void:
	var war: Dictionary = guild.war
	var builds: Array = war.get("builds", [])
	var overview := GuildLook.card(b, 24, 18, "card", 12)
	var map := TerritoryMap.new()
	_map = map
	map.wide = int(G.cfg.map.width)
	map.tall = int(G.cfg.map.height)
	var hit := GuildLook.button("", func(): guild.visit(map.destination(map.get_local_mouse_position())), "", Vector2(0, 520))
	hit.tooltip_text = "前往地图"
	overview.add_child(hit)
	hit.add_child(map)
	UI.cover(map)
	var stats := UI.row(overview, 12)
	var gates := 0
	for id in a.cities:
		if G.find(G.cfg.map.cities, id).get("kind") == "gate":
			gates += 1
	for entry in [["领土格数", int(war.get("area", 0))], ["城池", a.cities.size() - gates], ["关隘", gates]]:
		var stat := UI.col(stats, 4)
		stat.add_child(UI.mid(GuildLook.number(GuildLook.caption("", 34, GuildLook.GOLD, true), entry[1], "land.%s.%s" % [a.id, entry[0]])))
		stat.add_child(UI.mid(GuildLook.caption(entry[0], 27, GuildLook.MUTED)))
	# 图例只作注脚，压在图的左下角，免得与下面的数字连着读
	var legend := UI.row(hit, 14)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry in [["本盟", MINE], ["他盟", FOE], ["未占领", NEUTRAL]]:
		var word := GuildLook.caption("■ " + entry[0], 26, entry[1])
		UI.outline(word, 8, Color("120d0a"))
		legend.add_child(word)
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	legend.position += Vector2(16, -10)
	legend.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_paint(map, {})
	refresh_map.call_deferred()

	var head := UI.row(b, 12)
	head.add_child(UI.wide(GuildLook.caption("旗帜与设施", 38, GuildLook.IVORY, true)))
	head.add_child(guild.pages.arms.icon_button("g_info", "设施说明", _rules))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	b.add_child(chips)
	for k in G.cfg.war.structures:
		var count := builds.filter(func(x): return x.kind == k.id).size()
		if k.id != "farm":
			chips.add_child(GuildLook.status("%s %d/%d" % [k.name, count, int(war.get("limits", {}).get(k.id, k.limit))]))
		elif guild.pages.town.farms_open() or count > 0:
			chips.add_child(GuildLook.status("农田 %d" % count))
	if builds.is_empty():
		GuildLook.empty(b, "暂无同盟设施", "i_flag")
	for x in builds:
		_structure(b, x)

func refresh_map() -> void:
	if _fetching or not G.online or not is_instance_valid(_map) or not _map.is_inside_tree():
		return
	var id: String = a.id
	_fetching = true
	var powers = await guild.request("map.powers", {}, true)
	_fetching = false
	if powers is Dictionary and G.player.allianceId == id and is_instance_valid(_map) and _map.is_inside_tree():
		_paint(_map, powers)

func _cell(site: Dictionary) -> Vector2i:
	return Vector2i(int(site.q) + floori(float(site.r) / 2.0), int(site.r))

func _paint(map: TerritoryMap, powers: Dictionary) -> void:
	var own_id: String = a.id
	var width: int = map.wide
	var whole := Rect2i(0, 0, width, map.tall)
	var owners := {}
	var sites: Array = G.cfg.map.cities
	var builds: Array = guild.war.get("builds", [])
	if powers.has("land"):
		for id in powers.land:
			for index in powers.land[id]:
				owners[Vector2i(int(index) % width, int(index) / width)] = id
	else:
		_estimate(owners, sites, builds, own_id, whole)
		if main.current == "world" and is_instance_valid(main.screen):
			var seen = main.screen.get("_owners")
			if seen is Dictionary:
				for h in seen:
					owners[Vector2i(h.x + floori(h.y / 2.0), h.y)] = seen[h]
	var focus: Array[Vector2i] = []
	for cell in owners:
		if owners[cell] == own_id:
			focus.append(cell)
	for site in sites:
		if site.id in a.cities:
			focus.append(_cell(site))
	for x in builds:
		focus.append(_cell(x))
	if focus.is_empty():
		var home = G.player.get("home")
		focus.append(_cell(home) if home is Dictionary else CENTER)
	var low := focus[0]
	var high := focus[0]
	for cell in focus:
		low = low.min(cell)
		high = high.max(cell)
	var span := (high - low + Vector2i(21, 21)).max(Vector2i(40, 26)).min(whole.size)
	var origin := ((low + high - span + Vector2i.ONE) / 2).clamp(Vector2i.ZERO, whole.size - span)
	var bounds := Rect2i(origin, span)
	var ink := Image.create(span.x, span.y, false, Image.FORMAT_RGBA8)
	for cell in owners:
		if bounds.has_point(cell):
			var blend := Color(MINE if owners[cell] == own_id else FOE, 0.55)
			ink.set_pixelv(cell - origin, blend)
	var markers := []
	for site in sites:
		if not bounds.has_point(_cell(site)):
			continue
		var holder = powers.get("cities", {}).get(site.id)
		var own: bool = holder == own_id if powers.has("cities") else site.id in a.cities
		var tone := MINE if own else FOE if holder != null else NEUTRAL
		var art := UI.tex("res://art/map/city%d.png" % clampi(int(site.tier), 1, 3)) if site.kind != "gate" else null
		markers.append({"site": site, "own": own, "tone": tone, "art": art})
	for x in builds:
		if bounds.has_point(_cell(x)):
			var art := UI.tex("res://art/map/b_%s.png" % str(STRUCTURE_ART.get(x.kind, x.kind)))
			markers.append({"site": x, "own": true, "tone": MINE, "art": art})
	map.set_view(bounds, ImageTexture.create_from_image(ink), markers)

func _estimate(owners: Dictionary, sites: Array, builds: Array, own_id: String, whole: Rect2i) -> void:
	var territory: Dictionary = cfg.territory
	for site in sites:
		if site.id in a.cities:
			var reach: int = int(territory.gate) if site.kind == "gate" else int(territory.city[int(site.tier)])
			var cached: Dictionary = guild.pages.cities.cache.get(site.id, {})
			reach += int(cached.get("effect", {}).get("reach", 0))
			_mark(owners, site, reach, own_id, whole)
	for x in builds:
		var reach := int(territory.reach.get(x.kind, 0))
		if reach > 0 and not x.end:
			_mark(owners, x, reach, own_id, whole)

func _mark(owners: Dictionary, site: Dictionary, reach: int, id: String, whole: Rect2i) -> void:
	for dq in range(-reach, reach + 1):
		for dr in range(maxi(-reach, -dq - reach), mini(reach, -dq + reach) + 1):
			var r := int(site.r) + dr
			var cell := Vector2i(int(site.q) + dq + floori(r / 2.0), r)
			if whole.has_point(cell):
				owners[cell] = id

func _structure(parent: Node, x: Dictionary) -> void:
	var k := G.find(G.cfg.war.structures, x.kind)
	if k.is_empty():
		return
	var farm: bool = x.kind == "farm"
	var title: String = k.name if not farm or int(x.level) == 0 else "%s · %d级" % [k.name, int(x.level)]
	var row: HBoxContainer = guild.pages.arms.detail_row(parent, title, guild.visit.bind(x), 170)
	var art := str(STRUCTURE_ART.get(x.kind, x.kind))
	row.add_child(UI.icon_of("map/b_" + art, 80))
	var detail := UI.col(row, 4)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail.add_child(GuildLook.trim(GuildLook.caption(title, 34, GuildLook.GOLD, true)))
	var brief := G.xy(x.q, x.r)
	var levels = cfg.farm.get("levels")
	if farm and not x.end and levels is Array and int(x.level) in range(1, levels.size() + 1):
		brief += "   日产粮食 %s" % UI.num(levels[int(x.level) - 1].daily)
	detail.add_child(GuildLook.trim(GuildLook.caption(brief, 27, GuildLook.MUTED)))
	if x.end:
		guild.pages.arms.timed(detail, x.start, x.end, "施工中  ", "land.build." + str(x.id))
	elif not farm:
		detail.add_child(GuildLook.progress(x.hp, k.hp, 12, "land.hp." + str(x.id)))
		var cost := ceili((k.hp - x.hp) * k.cost / k.hp / 2.0)
		if cost > 0 and guild.can("hq" if x.kind == "hq" else "raise"):
			var repair := GuildLook.secondary("修缮 " + str(cost), func(): await guild.act("build.repair", {"q": x.q, "r": x.r}), a.funds >= cost)
			repair.custom_minimum_size = Vector2(218, 88)
			repair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(repair)
	row.add_child(GuildLook.icon("g_next", 40, "›"))

func _rules() -> void:
	GuildLook.popup("设施说明", func(b):
		for k in G.cfg.war.structures:
			var card := GuildLook.card(b, 24, 16)
			card.add_child(GuildLook.caption(k.name, 32, GuildLook.GOLD, true))
			if k.id == "farm":
				if guild.pages.town.farms_open():
					card.add_child(GuildLook.note("每城最多 %d 处，须在城池周边 %d 格内选地修建。" % [int(cfg.farm.limit), int(cfg.farm.range)]))
				else:
					card.add_child(GuildLook.note("农田建设暂未开放"))
			else:
				card.add_child(GuildLook.note(k.note))
				card.add_child(GuildLook.note("铜钱 %s   工期 %s   范围 %d 格" % [UI.num(k.cost), UI.duration(G.ms(k.seconds)), int(k.range)]))
		for k in cfg.outposts:
			if not k.open:
				b.add_child(GuildLook.note("%s暂未开放" % k.name))
	)
