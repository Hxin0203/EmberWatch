extends CanvasLayer

signal selected_build(kind: int)
signal advance_requested
signal blessing_selected(index: int)
signal start_requested

const STATE = preload("res://run_state.gd")
const VITALS = preload("res://hud_vitals.gd")
const PHASE_NAMES := ["晴昼", "暮色回潮", "烬火提纯", "营造", "夜袭", "黎明", "烬灯熄灭"]

class InteractionKey extends Label:
	var fraction := 0.0

	func _draw() -> void:
		var center := size * 0.5
		draw_arc(center, 14, 0, TAU, 48, Color("#9a9073"), 1.2, true)
		if fraction > 0:
			draw_arc(center, 16, -PI / 2, TAU * fraction - PI / 2, 48, Color("#ffcb79"), 2.7, true)

var root: Control
var play: Control
var vitals: VITALS
var top: VBoxContainer
var phase_label: Label
var detail_label: Label
var inventory: Label
var load_label: Label
var progress: ProgressBar
var note: Label
var bottom: VBoxContainer
var build_bar: HBoxContainer
var build_buttons: Array[Button] = []
var foot: Label
var advance_button: Button
var overlay: CenterContainer
var overlay_content: VBoxContainer
var hint: Label
var interaction: PanelContainer
var interaction_action: Label
var interaction_detail: Label
var interaction_key: InteractionKey
var build_toggle: Button
var note_timeout := 0.0
var last_mode := -99

func panel_style(bg: Color, border: Color, radius: int = 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func label(content: String, size: int, tint := Color("#f2e3c8")) -> Label:
	var item := Label.new()
	item.text = content
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",tint)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func placement(control: Control, x: float, y: float, a: Vector2, b: Vector2) -> void:
	control.anchor_left = x
	control.anchor_right = x
	control.anchor_top = y
	control.anchor_bottom = y
	control.offset_left = a.x
	control.offset_top = a.y
	control.offset_right = b.x
	control.offset_bottom = b.y

func boxed(parent: Control, x: float, y: float, a: Vector2, b: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", panel_style(Color("#192422ec"), Color("#8d8463d6")))
	parent.add_child(panel)
	placement(panel, x, y, a, b)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",5)
	panel.add_child(stack)
	return stack

func setup() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Arial"])
	var skin := Theme.new()
	skin.default_font = font
	skin.default_font_size = 17
	skin.set_color("font_color","Button",Color("#e7d4ad"))
	skin.set_color("font_hover_color","Button",Color("#fff1d5"))
	skin.set_color("font_pressed_color","Button",Color("#fff1d5"))
	skin.set_stylebox("normal","Button",panel_style(Color("#33392d"),Color("#82724e"),5))
	skin.set_stylebox("hover","Button",panel_style(Color("#50533a"),Color("#d2a15f"),5))
	skin.set_stylebox("pressed","Button",panel_style(Color("#716043"),Color("#ecc17e"),5))
	root.theme = skin
	play = Control.new()
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(play)
	play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var identity := boxed(play, 0, 0, Vector2(20, 19), Vector2(242, 99))
	vitals = VITALS.new()
	identity.add_child(vitals)
	top = boxed(play,0.5,0,Vector2(-133,19),Vector2(133,101))
	phase_label = label("",23)
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(phase_label)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size.y = 3
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for track in ["background", "fill"]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color("#514e40") if track == "background" else Color("#e7b475")
		progress.add_theme_stylebox_override(track, bar)
	top.add_child(progress)
	detail_label = label("",15,Color("#dac298"))
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(detail_label)
	var stash := boxed(play,1,0,Vector2(-239,19),Vector2(-20,99))
	inventory = label("",18)
	inventory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stash.add_child(inventory)
	load_label = label("",14,Color("#cabd9c"))
	load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stash.add_child(load_label)
	stash.alignment = BoxContainer.ALIGNMENT_CENTER
	note = label("",17,Color("#ffcc83"))
	note.add_theme_constant_override("outline_size",7)
	note.add_theme_color_override("font_outline_color",Color("#1c201d"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play.add_child(note)
	placement(note,0.5,0,Vector2(-350,110),Vector2(350,139))

	bottom = boxed(play,0.5,1,Vector2(-496,-109),Vector2(496,-17))
	build_bar = HBoxContainer.new()
	build_bar.add_theme_constant_override("separation",7)
	bottom.add_child(build_bar)
	for i in range(STATE.CONFIG.data.buildings.size()):
		var spec: Dictionary = STATE.CONFIG.data.buildings[i]
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size",15)
		button.text = "%d  %s" % [i+1,spec.name]
		button.tooltip_text = "%s\n%d 木 · %d 石" % [spec.role,spec.wood,spec.stone]
		button.pressed.connect(func() -> void: selected_build.emit(i))
		build_bar.add_child(button)
		build_buttons.append(button)
	build_toggle = Button.new()
	build_toggle.text = "B   营造"
	build_toggle.focus_mode = Control.FOCUS_NONE
	build_toggle.pressed.connect(func() -> void: selected_build.emit(1))
	build_bar.add_child(build_toggle)
	hint = label("",16,Color("#f3d69f"))
	build_bar.add_child(hint)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_bar.add_child(spacer)
	advance_button = Button.new()
	advance_button.focus_mode = Control.FOCUS_NONE
	advance_button.pressed.connect(func() -> void: advance_requested.emit())
	build_bar.add_child(advance_button)
	foot = label("",14,Color("#d8c6a5"))
	bottom.add_child(foot)
	make_interaction()
	overlay = CenterContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", panel_style(Color("#18201cf6"),Color("#ba9059"),12))
	overlay.add_child(screen)
	overlay_content = VBoxContainer.new()
	overlay_content.add_theme_constant_override("separation",13)
	screen.add_child(overlay_content)

func show_notice(message: String) -> void:
	note.text = message
	note_timeout = 3.5

func make_interaction() -> void:
	interaction = PanelContainer.new()
	interaction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction.add_theme_stylebox_override("panel", panel_style(Color("#17231ff3"), Color("#d0a567"), 7))
	play.add_child(interaction)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	interaction.add_child(row)
	interaction_key = InteractionKey.new()
	interaction_key.text = "E"
	interaction_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interaction_key.custom_minimum_size = Vector2(34, 34)
	interaction_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_key.add_theme_font_size_override("font_size", 16)
	interaction_key.add_theme_color_override("font_color", Color("#ffe2a8"))
	row.add_child(interaction_key)
	var captions := VBoxContainer.new()
	captions.alignment = BoxContainer.ALIGNMENT_CENTER
	captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	captions.add_theme_constant_override("separation", 0)
	row.add_child(captions)
	interaction_action = label("", 16)
	interaction_detail = label("", 12, Color("#d3bc92"))
	captions.add_child(interaction_action)
	captions.add_child(interaction_detail)
	interaction.hide()

func show_interaction(screen_point: Vector2, action_text: String, detail_text: String, ratio: float) -> void:
	if interaction_action.text != action_text or interaction_detail.text != detail_text:
		interaction_action.text = action_text
		interaction_detail.text = detail_text
		interaction.reset_size()
	if not is_equal_approx(interaction_key.fraction, ratio):
		interaction_key.fraction = clampf(ratio, 0.0, 1.0)
		interaction_key.queue_redraw()
	interaction.show()
	interaction.position = (screen_point - Vector2(interaction.size.x * 0.5, interaction.size.y + 8)).round()

func update_ui(state, selected: int, candidate: String, paused: bool, in_menu: bool, marks: int, delta: float) -> void:
	note_timeout -= delta
	note.visible = note_timeout > 0
	play.visible = not in_menu and not paused and state.phase not in [STATE.Phase.BLESSING, STATE.Phase.WON, STATE.Phase.LOST]
	vitals.set_health(state.hearth_hp, state.hero_hp, float(STATE.CONFIG.data.hearth_health), float(STATE.CONFIG.data.hero_health))
	phase_label.text = "%02d / 07   ·   %s" % [state.day, PHASE_NAMES[state.phase]]
	var time_limit := float(STATE.CONFIG.data.day_seconds) - (15 if state.day == 7 else 0)
	if state.phase == STATE.Phase.DUSK:
		time_limit = float(STATE.CONFIG.data.dusk_seconds)
	if state.phase == STATE.Phase.BUILD:
		time_limit = float(STATE.CONFIG.data.prep_seconds)
	var timed: bool = state.phase in [STATE.Phase.DAY,STATE.Phase.DUSK,STATE.Phase.BUILD]
	progress.max_value = time_limit
	progress.value = maxf(0,state.remaining) if timed else 0
	progress.visible = timed
	detail_label.text = "%02d 秒  ·  今夜来向 %s" % [ceili(maxf(0,state.remaining)),state.warning()] if timed else "来向 %s  ·  敌潮 %d / %d" % [state.warning(),state.spawned,state.wave_count()]
	if timed and state.wave_count() != int(state.wave().count):
		detail_label.text += "  ·  敌潮 %+d" % (state.wave_count()-int(state.wave().count))
	inventory.text = "木材  %d     烬石  %d" % [state.wood, state.stone]
	load_label.text = "行囊 %d/%d　木%d 石%d 样%d" % [state.load_size(), int(STATE.CONFIG.data.carry_limit),
		state.pack.x, state.pack.y, state.pack.z]
	var usable: bool = state.can_build()
	var choosing: bool = usable and (selected >= 0 or state.phase == STATE.Phase.BUILD)
	build_toggle.visible = usable and not choosing
	for i in range(build_buttons.size()):
		build_buttons[i].visible = choosing
		build_buttons[i].disabled = not usable
		build_buttons[i].set_pressed_no_signal(selected == i and usable)
	advance_button.visible = state.phase in [STATE.Phase.DAY,STATE.Phase.DUSK,STATE.Phase.BUILD]
	advance_button.text = "F  点燃夜烽" if state.phase == STATE.Phase.BUILD else "F  提前归巢"
	foot.text = "WASD  移动       E  交互       Shift  冲刺       V  镜头       Esc  暂停"
	if state.phase == STATE.Phase.NIGHT:
		foot.text = "WASD  移动       空格 / 左键  攻击       Shift  冲刺       V  镜头       Esc  暂停"
	if selected >= 0 and usable:
		var spec: Dictionary = STATE.CONFIG.data.buildings[selected]
		foot.text = "%s    木 %d / 石 %d     ·     %s       左键 落成    U 升级    X 拆除    右键 取消" % [spec.role, spec.wood, spec.stone, candidate]
	elif choosing:
		foot.text = "1–6  选择工事       U  升级       X  拆除       V  镜头"
		if not candidate.is_empty():
			foot.text = candidate + "       " + foot.text
	hint.visible = not choosing
	hint.text = candidate
	if candidate.is_empty():
		match state.phase:
			STATE.Phase.DAY: hint.text = "在暮色前携物资返营"
			STATE.Phase.DUSK: hint.text = "撤回烬火范围内"
			STATE.Phase.NIGHT: hint.text = "守住烬火   ·   已击退 %d" % state.kills
	var half_width := 475.0 if choosing else 260.0
	placement(bottom.get_parent(), 0.5, 1, Vector2(-half_width, -96), Vector2(half_width, -17))
	var mode: int = -2 if in_menu else (-3 if paused else int(state.phase))
	if last_mode == mode:
		return
	last_mode = mode
	for child in overlay_content.get_children():
		overlay_content.remove_child(child)
		child.queue_free()
	overlay.visible = mode in [-2,-3,STATE.Phase.BLESSING,STATE.Phase.WON,STATE.Phase.LOST]
	if not overlay.visible:
		return
	if mode == STATE.Phase.BLESSING:
		message_line("烬火赐福",34)
		message_line("从今日带回的样本中提纯，选择一项加护。",17)
		for i in range(state.offers.size()):
			var relic: Array = STATE.RELICS[state.offers[i]]
			action("%d   %s    ·    %s" % [i+1,relic[0],relic[1]],func() -> void: blessing_selected.emit(i))
	elif mode == -2:
		message_line("烬 灯 守 望",48)
		message_line("在灰雾退散的短暂白昼搜集物资，入夜前筑起防线。",18)
		message_line("前哨灰烬  %d" % marks,16)
		action("开始守望  ·  Enter", func() -> void: start_requested.emit())
	elif mode == -3:
		message_line("守望暂停",32)
		action("继续  ·  Esc", func() -> void: start_requested.emit())
	else:
		message_line("熬过日蚀" if state.phase == STATE.Phase.WON else "前哨失守",36)
		message_line("第 %d 日   ·   击退 %d   ·   累计灰烬 %d" % [state.day,state.kills,marks],17)
		action("重新守望  ·  Enter", func() -> void: start_requested.emit())

func message_line(content: String, size: int) -> void:
	var line := label(content,size)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_content.add_child(line)

func action(content: String, callable: Callable) -> void:
	var button := Button.new()
	button.text = content
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callable)
	overlay_content.add_child(button)
