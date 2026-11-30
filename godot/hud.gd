extends CanvasLayer

signal selected_build(kind: int)
signal advance_requested
signal blessing_selected(index: int)
signal start_requested

const STATE = preload("res://run_state.gd")

var root: Control
var top: VBoxContainer
var phase_label: Label
var detail_label: Label
var inventory: Label
var progress: ProgressBar
var mission: Label
var note: Label
var bottom: VBoxContainer
var build_bar: HBoxContainer
var build_buttons: Array[Button] = []
var foot: Label
var advance_button: Button
var overlay: CenterContainer
var overlay_content: VBoxContainer
var hint: Label
var note_timeout := 0.0
var last_mode := -99

func panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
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
	panel.add_theme_stylebox_override("panel", panel_style(Color("#18211fe8"),Color("#ae8b5684")))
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

	var identity := boxed(root,0,0,Vector2(26,24),Vector2(294,112))
	identity.add_child(label("烬 灯 守 望",26))
	identity.add_child(label("灰松前哨  /  EMBERWATCH",13,Color("#cda66a")))
	top = boxed(root,0.5,0,Vector2(-188,24),Vector2(188,126))
	phase_label = label("",25)
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(phase_label)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size.y = 4
	progress.add_theme_stylebox_override("background", panel_style(Color("#393c31"),Color("#544733"),2))
	progress.add_theme_stylebox_override("fill", panel_style(Color("#c69655"),Color("#d5a760"),2))
	top.add_child(progress)
	detail_label = label("",15,Color("#dac298"))
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(detail_label)
	var stash := boxed(root,1,0,Vector2(-327,24),Vector2(-26,114))
	stash.add_child(label("营地库存 / 行囊",15,Color("#cda66a")))
	inventory = label("",16)
	stash.add_child(inventory)
	mission = label("",18,Color("#fff0cb"))
	mission.add_theme_constant_override("outline_size",6)
	mission.add_theme_color_override("font_outline_color",Color("#1c201dee"))
	root.add_child(mission)
	placement(mission,0,1,Vector2(35,-187),Vector2(600,-153))
	note = label("",17,Color("#ffcc83"))
	note.add_theme_constant_override("outline_size",7)
	note.add_theme_color_override("font_outline_color",Color("#1c201d"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(note)
	placement(note,0.5,0,Vector2(-350,142),Vector2(350,177))

	bottom = boxed(root,0.5,1,Vector2(-694,-103),Vector2(694,-23))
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
	hint = label("",19,Color("#ffdf9f"))
	hint.add_theme_constant_override("outline_size",7)
	hint.add_theme_color_override("font_outline_color",Color("#1c201d"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)
	placement(hint,0.5,1,Vector2(-420,-148),Vector2(420,-119))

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

func update_ui(state, selected: int, candidate: String, paused: bool, in_menu: bool, marks: int, delta: float) -> void:
	note_timeout -= delta
	note.visible = note_timeout > 0
	var labels := ["白昼", "暮色回潮", "烬火提纯", "营造", "夜袭", "黎明", "烬灯熄灭"]
	phase_label.text = "%02d / 07   %s" % [state.day,labels[state.phase]]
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
	inventory.text = "木 %02d   烬石 %02d   /   %d·%d·%d" % [state.wood,state.stone,state.pack.x,state.pack.y,state.pack.z]
	var objective := ["出营搜集资源，在灰雾回潮前撤离","撤回营地，保住背包里的物资","选择一项赐福","沿预告方向布防","守住烬火核心","幸存","前哨失守"]
	mission.text = "%s    核心 %d  /  守望者 %d" % [objective[state.phase], maxf(0,state.hearth_hp),maxf(0,state.hero_hp)]
	var usable: bool = state.can_build()
	for i in range(build_buttons.size()):
		build_buttons[i].disabled = not usable
		build_buttons[i].set_pressed_no_signal(selected == i and usable)
	advance_button.visible = state.phase in [STATE.Phase.DAY,STATE.Phase.DUSK,STATE.Phase.BUILD]
	advance_button.text = "F  点燃夜烽" if state.phase == STATE.Phase.BUILD else "F  提前归巢"
	foot.text = "WASD 移动    E 采集 / 入库    Shift 冲刺    空格 / 左键 攻击    V 切换镜头    Esc 暂停"
	if state.phase == STATE.Phase.NIGHT:
		foot.text += "     已击退 %d" % state.kills
	if selected >= 0 and usable:
		var spec: Dictionary = STATE.CONFIG.data.buildings[selected]
		foot.text = "%s · %s    %d 木 / %d 石      左键落成   U 升级   X 拆除   右键取消" % [spec.name,spec.role,spec.wood,spec.stone]
	hint.text = candidate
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
