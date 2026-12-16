extends Control

const FONT = preload("res://font.ttf")
var world: Node3D
var overlay: ColorRect
var status: Label
var coords: Label
var hint: Label
var palette: HBoxContainer
var crosshair: Label
var mobile = false
var mobile_buttons: HBoxContainer
var buttons: Array = []
var menu_title: Label
var start_button: Button
var has_started = false
var last_selected = -1
var craft_buttons: Array = []
var resources: Label
var quest_label: Label
var dialog_panel: PanelContainer
var dialog_name: Label
var dialog_text: Label
var progress_label: Label
var music_button: Button

func style(color: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box

func label(text: String, font_size: int, color: Color) -> Label:
	var node = Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_shadow_color", Color(0.03, 0.08, 0.09, 0.7))
	node.add_theme_constant_override("shadow_offset_x", 1)
	node.add_theme_constant_override("shadow_offset_y", 2)
	return node

func button(text: String, callback: Callable) -> Button:
	var node = Button.new()
	node.text = text
	node.add_theme_stylebox_override("normal", style(Color("183d43"), Color("507276")))
	node.add_theme_stylebox_override("hover", style(Color("31616a"), Color("b8e1c5")))
	node.add_theme_stylebox_override("pressed", style(Color("487f6b"), Color("f3d69a")))
	node.add_theme_font_size_override("font_size", 17)
	node.pressed.connect(callback)
	node.focus_mode = Control.FOCUS_NONE
	return node

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme_resource = Theme.new()
	var readable_font = FontVariation.new()
	readable_font.base_font = FONT
	readable_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
	theme_resource.default_font = readable_font
	theme = theme_resource
	mobile = DisplayServer.is_touchscreen_available()
	if OS.has_feature("web"):
		mobile = mobile or bool(JavaScriptBridge.eval("window.matchMedia('(pointer: coarse)').matches"))
	var header = HBoxContainer.new()
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 18
	header.offset_top = 14
	header.offset_right = -18
	header.add_theme_constant_override("separation", 8)
	add_child(header)
	var brand = label("블록 아일랜드 · 꺼진 등대의 섬", 20, Color("fff4d7"))
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(brand)
	header.add_child(button("장비", world.cycle_tool))
	header.add_child(button("제작 / 메뉴", world.pause_game))
	coords = label("", 13, Color("e9f1de"))
	coords.position = Vector2(20, 64)
	add_child(coords)
	var quest_box = PanelContainer.new()
	quest_box.name = "QuestBox"
	quest_box.add_theme_stylebox_override("panel", style(Color(0.03, 0.1, 0.11, 0.72), Color("6f9a7a")))
	quest_box.position = Vector2(18, 92)
	quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(quest_box)
	quest_label = label("", 14, Color("fff4d7"))
	quest_box.add_child(quest_label)
	dialog_panel = PanelContainer.new()
	dialog_panel.add_theme_stylebox_override("panel", style(Color(0.03, 0.09, 0.1, 0.9), Color("e6c870")))
	dialog_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	dialog_panel.offset_left = -330
	dialog_panel.offset_right = 330
	dialog_panel.offset_top = 66
	dialog_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialog_panel)
	var dialog_box = VBoxContainer.new()
	dialog_panel.add_child(dialog_box)
	dialog_name = label("", 15, Color("ffd870"))
	dialog_box.add_child(dialog_name)
	dialog_text = label("", 16, Color("fffaf0"))
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.custom_minimum_size = Vector2(620, 0)
	dialog_box.add_child(dialog_text)
	var dialog_hint = label("Enter 다음", 11, Color(1, 1, 1, 0.5))
	dialog_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialog_box.add_child(dialog_hint)
	crosshair = label("+", 28, Color("fff9dc"))
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -9
	crosshair.offset_top = -20
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair)
	var footer = VBoxContainer.new()
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_top = -116
	footer.offset_bottom = -15
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)
	status = label("", 15, Color("fff2bd"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_child(status)
	palette = HBoxContainer.new()
	palette.alignment = BoxContainer.ALIGNMENT_CENTER
	palette.add_theme_constant_override("separation", 5)
	footer.add_child(palette)
	for i in range(7):
		var index = i
		var item = button(str(i + 1) + "\n" + world.BLOCK_NAMES[i], func(): world.selected = index)
		item.add_theme_font_size_override("font_size", 12)
		item.custom_minimum_size = Vector2(42, 48)
		item.tooltip_text = world.BLOCK_NAMES[i]
		palette.add_child(item)
		buttons.append(item)
	hint = label("", 13, Color("fff7df"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_child(hint)
	mobile_buttons = HBoxContainer.new()
	mobile_buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	mobile_buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	mobile_buttons.offset_left = -220
	mobile_buttons.offset_top = -210
	mobile_buttons.offset_right = -18
	mobile_buttons.offset_bottom = -155
	add_child(mobile_buttons)
	mobile_buttons.add_child(button("채굴", func(): world.edit_target(false)))
	mobile_buttons.add_child(button("쌓기", func(): world.edit_target(true)))
	mobile_buttons.add_child(button("점프", func(): world.player.jump_requested = true))
	make_overlay()
	refresh_overlay()

func make_overlay():
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.025, 0.085, 0.10, 0.78)
	add_child(overlay)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scroll)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", style(Color("102e33"), Color("597a69")))
	center.add_child(card)
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)
	var eyebrow = label("작은 섬 · 다섯 개의 빛 · 하나의 등대", 12, Color("b1d5b4"))
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(eyebrow)
	menu_title = label("블록 아일랜드", 34, Color("fff1ca"))
	menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(menu_title)
	var subtitle = label("꺼진 등대의 섬", 18, Color("ffd870"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(subtitle)
	var story_text = label("폭풍에 떠밀려 온 작은 섬. 등대지기 해솔을 도와\n빛의 조각 다섯 개를 찾고 무너진 등대를 다시 세우세요.", 14, Color("d6e4d4"))
	story_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(story_text)
	progress_label = label("", 14, Color("c9f0a8"))
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(progress_label)
	var instructions = label("WASD 이동 · 마우스 시점 · Space 점프 · Shift 달리기\n좌클릭(꾹) 채굴 · 우클릭 쌓기 · 1–7 / 휠 블록 선택\nE 장비 교체 · C 제작 · Enter 대사 넘기기 · Esc 메뉴\n모바일: 왼쪽 이동 · 오른쪽 시점 회전", 13, Color("aac4b6"))
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(instructions)
	start_button = button("섬 탐험하기  →", func():
		has_started = true
		world.begin())
	start_button.add_theme_stylebox_override("normal", style(Color("527d58"), Color("b2cf87")))
	content.add_child(start_button)
	resources = label("", 15, Color("fff2bd"))
	resources.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(resources)
	for i in range(1, 5):
		var index = i
		var craft = button("", func(): world.craft_tool(index))
		content.add_child(craft)
		craft_buttons.append(craft)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(row)
	row.add_child(button("저장", world.save_world))
	row.add_child(button("시작점", func(): world.respawn()))
	row.add_child(button("터치 조작", func():
		mobile = not mobile
		refresh_overlay()))
	music_button = button("배경음", world.toggle_music)
	row.add_child(music_button)
	var reset_row = HBoxContainer.new()
	reset_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(reset_row)
	reset_row.add_child(button("섬을 처음부터 다시 시작", world.reset_island))
	var note = label("나무 채굴 → 목재 → 장비 제작 · 내구도 60\n나무 설치는 목재 1개 · 나머지 블록 무제한 · 자동 저장", 12, Color("acc7b8"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(note)

func refresh_overlay():
	overlay.visible = not world.active
	crosshair.visible = world.active
	mobile_buttons.visible = mobile and world.active
	menu_title.text = ("등대에 불이 켜졌다" if world.beacon_lit else "잠시 쉬어가기") if has_started else "블록 아일랜드"
	start_button.text = "계속 탐험하기  →" if has_started else "섬 탐험하기  →"

func _process(_dt):
	music_button.text = "배경음 " + ("켬" if world.music_on else "끔")
	progress_label.text = "진행: 퀘스트 %d / 5 · 빛의 조각 %d / 5%s" % [mini(world.quest, 5), world.relics_found.count(true), " · 엔딩 달성!" if world.beacon_lit else ""]
	if world.quest < world.Story.QUESTS.size():
		var q: Dictionary = world.Story.QUESTS[world.quest]
		var extra = ""
		if q.id == "relics":
			var r = world.nearest_relic()
			if r >= 0:
				var d: Vector3 = world.relic_nodes[r].position - world.player.position
				var dirs = ["북", "북동", "동", "남동", "남", "남서", "서", "북서"]
				var ang = fposmod(atan2(d.x, -d.z), TAU)
				extra = "\n가장 가까운 조각: %s %dm · %s" % [dirs[int(round(ang / (TAU / 8))) % 8], int(Vector2(d.x, d.z).length()), world.Story.RELIC_HINTS[r]]
		elif q.id == "beacon":
			var b = world.Story.BEACON
			var d2 = Vector2(b.x + 0.5 - world.player.position.x, b.y + 0.5 - world.player.position.z)
			extra = "\n등대 터까지 %dm (남서쪽 바닷가 돌 기단)" % int(d2.length())
		quest_label.text = "퀘스트 %d · %s\n%s\n%s%s" % [world.quest + 1, q.title, q.desc, world.quest_progress(), extra]
	else:
		quest_label.text = "등대가 섬을 비추고 있어요\n자유롭게 섬을 꾸며 보세요" + (" · 밤" if world.is_night() else "")
	get_node("QuestBox").visible = world.active
	dialog_panel.visible = not world.dialog_queue.is_empty()
	if dialog_panel.visible:
		dialog_name.text = world.dialog_queue[0][0]
		dialog_text.text = world.dialog_queue[0][1]
	resources.text = "목재 %d개 · 장착: %s" % [world.wood, world.TOOL_NAMES[world.equipped]]
	var uses = ["나무", "잎", "흙·모래", "돌·벽돌"]
	for i in range(4):
		var index = i + 1
		craft_buttons[i].text = "%s · %s  |  %s" % [world.TOOL_NAMES[index], uses[i], ("장착 (%d/60)" % world.tools[index]) if world.tools[index] > 0 else ("제작: 목재 %d개" % world.TOOL_COSTS[index])]
		craft_buttons[i].disabled = world.tools[index] == 0 and world.wood < world.TOOL_COSTS[index]
	coords.text = "X %d   Y %d   Z %d   /   로컬 월드" % [world.player.position.x, world.player.position.y, world.player.position.z]
	status.text = world.message if world.message_time > 0 else ""
	hint.text = world.BLOCK_NAMES[world.selected] + (" · 목재 %d" % world.wood if world.selected == 4 else " · ∞") + "   |   " + world.TOOL_NAMES[world.equipped] + (" %d/60" % world.tools[world.equipped] if world.equipped > 0 else "") + ("   |   왼쪽 이동 · 오른쪽 시점" if mobile else "   |   좌클릭 채굴 · 우클릭 쌓기 · Esc 고정 해제")
	if last_selected != world.selected:
		last_selected = world.selected
		for i in range(buttons.size()):
			var color: Color = world.COLORS[i]
			var tile = style(color.darkened(0.35), Color("ffe2a2") if i == world.selected else Color(0.1, 0.2, 0.2, 0.7))
			tile.content_margin_left = 6
			tile.content_margin_right = 6
			for state in ["normal", "hover", "pressed"]: buttons[i].add_theme_stylebox_override(state, tile)
	queue_redraw()

func _draw():
	if mobile and world.active:
		var origin = world.player.move_origin if world.player.move_touch >= 0 else Vector2(85, size.y - 205)
		draw_circle(origin, 57, Color(0.03, 0.12, 0.13, 0.3))
		draw_arc(origin, 57, 0, TAU, 40, Color(0.9, 1, 0.9, 0.3), 2)
		draw_circle(origin + world.player.touch_axis * 38, 23, Color(0.85, 0.95, 0.85, 0.5))
