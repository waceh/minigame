extends RefCounted
# 도트 UI 공용 도구: 글꼴, 글자, 패널, 아이콘, 장수 그림
const UNITS := preload("res://art/units_hd.png")
const ENEMIES := preload("res://art/enemies_hd.png")
const BOSSES := preload("res://art/bosses_hd.png")
const ICONS := preload("res://art/icons.png")
const LOGO := preload("res://art/logo.png")
const FRAME := {"idle0": 0, "idle1": 1, "walk0": 2, "walk1": 3, "wind": 4, "strike": 5}
const ICON_NAMES := ["gold", "jade", "skull", "flag", "clock", "sword", "shield", "stop", "book", "up", "dice", "scroll", "speed", "pause", "sound", "mute", "star", "crown", "bolt", "sword2", "gate", "people", "lock", "pin", "heal", "card", "fist", "gift", "chat", "target"]
const INK := Color("1d1526")
const GOLD := Color("f4c542")
const CREAM := Color("fff6dc")

static var _big: FontFile
static var _small: FontFile
static var _row: Dictionary = {}

static func crisp(path: String) -> FontFile:
	var f: FontFile = load(path)
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	return f

static func big() -> FontFile:
	if _big == null:
		_big = crisp("res://fonts/Galmuri11-Bold.ttf")
	return _big

static func small() -> FontFile:
	if _small == null:
		_small = crisp("res://fonts/Galmuri9.ttf")
	return _small

static func font_for(size: int) -> FontFile:
	return small() if size == 10 or size == 20 or size == 30 else big()

# align: 0 왼쪽, 1 가운데, 2 오른쪽. pos는 글자 윗변 기준
static func text(ci: CanvasItem, pos: Vector2, s: String, size: int = 24, col: Color = CREAM, align: int = 0, outline: Color = INK, width: float = -1) -> float:
	var f := font_for(size)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x
	if align == 1:
		x -= w * 0.5
	elif align == 2:
		x -= w
	x = round(x / 2.0) * 2.0
	var y: float = round(pos.y / 2.0) * 2.0 + f.get_ascent(size)
	if outline.a > 0:
		var o := 2.0 if size < 30 else 4.0
		for d in [Vector2(-o, 0), Vector2(o, 0), Vector2(0, -o), Vector2(0, o), Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o), Vector2(0, o * 2), Vector2(-o, o * 2), Vector2(o, o * 2)]:
			ci.draw_string(f, Vector2(x, y) + d, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline)
	ci.draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w

static func text_plain(ci: CanvasItem, pos: Vector2, s: String, size: int = 20, col: Color = CREAM, align: int = 0) -> float:
	return text(ci, pos, s, size, col, align, Color(0, 0, 0, 0))

static func width(s: String, size: int = 24) -> float:
	return font_for(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

# 여러 줄 (자동 줄바꿈)
static func wrap(ci: CanvasItem, pos: Vector2, s: String, max_w: float, size: int = 20, col: Color = CREAM, line_h: float = 26, outline: Color = Color(0, 0, 0, 0)) -> float:
	var y := pos.y
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			var trial := word if line == "" else line + " " + word
			if width(trial, size) > max_w and line != "":
				text(ci, Vector2(pos.x, y), line, size, col, 0, outline)
				y += line_h
				line = word
			else:
				line = trial
		text(ci, Vector2(pos.x, y), line, size, col, 0, outline)
		y += line_h
	return y - pos.y

# ── 패널 ──
const STYLES := {
	"lacquer": [Color("2a1a22"), Color("6e2a2e"), Color("8e3a36"), Color("4a1c22"), Color("f4c542")],
	"night": [Color("161226"), Color("262040"), Color("362c58"), Color("1a1630"), Color("8a7ad0")],
	"paper": [Color("3a2a1e"), Color("e8d4a8"), Color("fff0c8"), Color("c8ac7c"), Color("8a5a3a")],
	"wood": [Color("24160e"), Color("6e4826"), Color("8e5e34"), Color("4a2e1a"), Color("c8945a")],
	"jade": [Color("10261e"), Color("1e5a44"), Color("2a7a5c"), Color("143e30"), Color("8cffc0")],
	"dark": [Color("120e1c"), Color("221c30"), Color("2c2440"), Color("17121f"), Color("4a4068")],
	"gold": [Color("2a1a0a"), Color("c8902a"), Color("f4c542"), Color("8a5a1a"), Color("fff3a6")],
	"red": [Color("2a0e12"), Color("a8303a"), Color("d0483e"), Color("6e1c26"), Color("ffb0a0")],
	"gray": [Color("16121c"), Color("3a3446"), Color("4a4458"), Color("2a2434"), Color("6a6480")],
}

static func panel(ci: CanvasItem, r: Rect2, style: String = "lacquer", alpha: float = 1.0, trim: bool = true) -> void:
	var c: Array = STYLES[style]
	r = Rect2(round(r.position.x / 2) * 2, round(r.position.y / 2) * 2, round(r.size.x / 2) * 2, round(r.size.y / 2) * 2)
	var a := func(col: Color) -> Color: return Color(col.r, col.g, col.b, col.a * alpha)
	# 바깥 테두리 (모서리 깎기)
	ci.draw_rect(Rect2(r.position + Vector2(2, 0), Vector2(r.size.x - 4, r.size.y)), a.call(c[0]))
	ci.draw_rect(Rect2(r.position + Vector2(0, 2), Vector2(r.size.x, r.size.y - 4)), a.call(c[0]))
	var inner := r.grow(-2)
	ci.draw_rect(inner, a.call(c[1]))
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2)), a.call(c[2]))
	ci.draw_rect(Rect2(inner.position.x, inner.end.y - 2, inner.size.x, 2), a.call(c[3]))
	if trim and r.size.x > 24 and r.size.y > 24:
		var t := r.grow(-6)
		var tc: Color = a.call(Color(c[4].r, c[4].g, c[4].b, 0.55))
		ci.draw_rect(Rect2(t.position, Vector2(t.size.x, 2)), tc)
		ci.draw_rect(Rect2(t.position.x, t.end.y - 2, t.size.x, 2), tc)
		ci.draw_rect(Rect2(t.position, Vector2(2, t.size.y)), tc)
		ci.draw_rect(Rect2(t.end.x - 2, t.position.y, 2, t.size.y), tc)
		# 모서리 장식
		for p in [t.position, Vector2(t.end.x - 6, t.position.y), Vector2(t.position.x, t.end.y - 6), t.end - Vector2(6, 6)]:
			ci.draw_rect(Rect2(p, Vector2(6, 6)), a.call(c[4]))
			ci.draw_rect(Rect2(p + Vector2(2, 2), Vector2(2, 2)), a.call(c[0]))

static func bar(ci: CanvasItem, r: Rect2, k: float, fg: Color, bg: Color = Color("1d1526"), back: Color = Color("3a3046")) -> void:
	ci.draw_rect(r, bg)
	var inner := r.grow(-2)
	ci.draw_rect(inner, back)
	var w: float = round(inner.size.x * clampf(k, 0, 1) / 2.0) * 2.0
	if w > 0:
		ci.draw_rect(Rect2(inner.position, Vector2(w, inner.size.y)), fg)
		ci.draw_rect(Rect2(inner.position, Vector2(w, 2)), fg.lightened(0.35))
		if inner.size.y > 4:
			ci.draw_rect(Rect2(inner.position.x, inner.end.y - 2, w, 2), fg.darkened(0.3))

static func icon(ci: CanvasItem, name: String, pos: Vector2, scale: int = 2, mod: Color = Color.WHITE) -> void:
	var i := ICON_NAMES.find(name)
	if i < 0:
		return
	ci.draw_texture_rect_region(ICONS, Rect2(pos, Vector2(12, 12) * scale), Rect2(i * 12, 0, 12, 12), mod)

static func unit_row(id: int) -> int:
	if _row.is_empty():
		var txt := FileAccess.get_file_as_string("res://art/units_index.txt")
		var parts := txt.split(",")
		for i in range(parts.size()):
			_row[int(parts[i])] = i
	return _row.get(id, 0)

static func unit_region(id: int, frame: String) -> Rect2:
	return Rect2(FRAME.get(frame, 0) * 64, unit_row(id) * 64, 64, 64)

# 장수 전신 (발 위치 기준)
static func unit(ci: CanvasItem, id: int, feet: Vector2, frame: String = "idle0", scale: int = 2, flip: bool = false, mod: Color = Color.WHITE) -> void:
	var size := Vector2(32, 32) * scale
	var pos := feet - Vector2(16 * scale, 30 * scale)
	if flip:
		ci.draw_set_transform(Vector2(feet.x * 2, 0), 0, Vector2(-1, 1))
		ci.draw_texture_rect_region(UNITS, Rect2(pos, size), unit_region(id, frame), mod)
		ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		ci.draw_texture_rect_region(UNITS, Rect2(pos, size), unit_region(id, frame), mod)

# 초상화: 머리 부분을 크게
static func portrait(ci: CanvasItem, id: int, r: Rect2, frame: String = "idle0", mod: Color = Color.WHITE) -> void:
	var src := unit_region(id, frame)
	var crop := Rect2(src.position + Vector2(14, 10), Vector2(36, 36))
	# 2배 이상이면 정수 배율로 또렷하게, 작은 칸은 꽉 차게
	var fit: float = minf(r.size.x / crop.size.x, r.size.y / crop.size.y)
	var scale: float = floor(fit) if fit >= 1.0 else fit
	var size := crop.size * scale
	var pos := r.position + (r.size - size) * 0.5
	pos = Vector2(round(pos.x), round(pos.y))
	ci.draw_texture_rect_region(UNITS, Rect2(pos, size), crop, mod)

static func rank_color(rank: int) -> Color:
	return [Color("e8e4f0"), Color("6ee08a"), Color("5ac8ff"), Color("c88aff"), Color("ffc83a"), Color("ff6a8a")][clampi(rank, 0, 5)]
