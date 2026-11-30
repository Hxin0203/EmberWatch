extends Node3D

const STATE = preload("res://run_state.gd")
const ART = preload("res://outpost_art.gd")
const HUD = preload("res://hud.gd")
const SHADE = preload("res://assets/shade.png")
const CAMERA = preload("res://outpost_camera.gd")
const FEEDBACK_AUDIO = preload("res://outpost_audio.gd")
const SITE = preload("res://exploration_site.gd")
const SITE_SCENE = preload("res://exploration_site.tscn")
const Save := "user://outpost.cfg"

var state := STATE.new()
var art := ART.new()
var ui := HUD.new()
@onready var camera: CAMERA = $FieldCamera
@onready var coverage: MeshInstance3D = $Coverage
@onready var audio: FEEDBACK_AUDIO = $FeedbackAudio
var hero: Node3D
var parts: Dictionary[String, Node3D] = {}
var building_nodes: Dictionary[Vector2i, Node3D] = {}
var enemy_nodes: Dictionary[int, Node3D] = {}
var site_nodes: Array[SITE] = []
var focused_site: SITE
var grid := MeshInstance3D.new()
var refuge := MeshInstance3D.new()
var ghost := Node3D.new()
var ghost_material := StandardMaterial3D.new()
var hovered := Vector2i(99,99)
var selected := -1
var menu := true
var paused := false
var marks := 0
var elapsed := 0.0
var dark := 0.0
var stride := 0.0
var last_hero := Vector2.ZERO
var last_day := 0

func _ready() -> void:
	configure_input()
	var save := ConfigFile.new()
	if save.load(Save) == OK:
		marks = maxi(0,int(save.get_value("progress","ashes",0)))
	add_child(art)
	art.setup(state)
	hero = ART.KEEPER.instantiate()
	add_child(hero)
	hero.scale = Vector3.ONE * 1.21
	for name in ["BodyRig","ArmL","ArmR","LegL","LegR","CloakRig"]:
		parts[name] = hero.find_child(name,true,false)
	camera.snap_to(state.hero)
	add_child(grid)
	add_child(refuge)
	add_child(ghost)
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.no_depth_test = true
	make_grid()
	make_refuge()
	add_child(ui)
	ui.setup()
	ui.selected_build.connect(select_build)
	ui.advance_requested.connect(func() -> void:
		if not menu and not paused:
			state.advance()
	)
	ui.blessing_selected.connect(func(index: int) -> void: state.bless(index))
	ui.start_requested.connect(start)
	connect_state()
	refresh()
	update_presentation(1.0)

func connect_state() -> void:
	state.changed.connect(refresh)
	state.notice.connect(ui.show_notice)
	state.effect.connect(add_effect)
	state.finished.connect(record_outcome)

func configure_input() -> void:
	var bindings := {"west":[KEY_A,KEY_LEFT],"east":[KEY_D,KEY_RIGHT],"north":[KEY_W,KEY_UP],
		"south":[KEY_S,KEY_DOWN],"interact":[KEY_E],"advance":[KEY_F],"dash":[KEY_SHIFT],
		"strike":[KEY_SPACE],"cancel":[KEY_ESCAPE],"begin":[KEY_ENTER],"upgrade":[KEY_U],
		"remove":[KEY_X],"build_toggle":[KEY_B],"camera_preset":[KEY_V]}
	for i in range(6):
		bindings["slot%d" % i] = [KEY_1 + i]
	for name: String in bindings:
		if InputMap.has_action(name):
			continue
		InputMap.add_action(name)
		for key: Key in bindings[name]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(name,event)

func move_input() -> Vector2:
	return Input.get_vector("west","east","north","south")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_preset"):
		camera.set_preset((camera.preset + 1) % camera.PITCHES.size())
		ui.show_notice("镜头 %d°" % int(camera.PITCHES[camera.preset]))
		return
	if event.is_action_pressed("begin"):
		if menu or paused or state.phase in [STATE.Phase.WON,STATE.Phase.LOST]:
			start()
		return
	if menu:
		return
	if event.is_action_pressed("cancel"):
		if selected >= 0:
			select_build(-1)
		elif state.phase not in [STATE.Phase.BLESSING,STATE.Phase.WON,STATE.Phase.LOST]:
			paused = not paused
		return
	if paused:
		return
	for i in range(6):
		if event.is_action_pressed("slot%d" % i):
			if state.phase == STATE.Phase.BLESSING:
				state.bless(i)
			else:
				select_build(i)
			return
	if event.is_action_pressed("build_toggle"):
		select_build(1 if selected < 0 else -1)
	elif event.is_action_pressed("interact"):
		state.interact()
	elif event.is_action_pressed("advance"):
		state.advance()
	elif event.is_action_pressed("dash"):
		state.sprint(move_input())
	elif event.is_action_pressed("strike"):
		state.strike()
	elif event.is_action_pressed("upgrade"):
		state.upgrade(cell_under_mouse())
	elif event.is_action_pressed("remove"):
		state.remove(cell_under_mouse())
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			select_build(-1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var ground := ground_at_screen(event.position)
			if selected >= 0 and state.can_build():
				state.place(selected,state.cell_at(ground))
			elif state.phase == STATE.Phase.NIGHT:
				var heading := ground - state.hero
				if not heading.is_zero_approx():
					state.aim = heading.normalized()
				state.strike()

func start() -> void:
	if paused:
		paused = false
		return
	if state.phase in [STATE.Phase.WON, STATE.Phase.LOST]:
		state = STATE.new(int(Time.get_unix_time_from_system()))
		connect_state()
		last_day = 0
		refresh()
	menu = false

func record_outcome(won: bool) -> void:
	marks += maxi(1,state.day - 1) + (5 if won else 0)
	var save := ConfigFile.new()
	save.set_value("progress","ashes",marks)
	if save.save(Save) != OK:
		ui.show_notice("灰烬记录写入失败")

func _physics_process(delta: float) -> void:
	if not menu and not paused:
		state.tick(delta, move_input())

func _process(delta: float) -> void:
	update_presentation(delta)

func update_presentation(delta: float) -> void:
	elapsed += delta
	var goal := 0.0
	match state.phase:
		STATE.Phase.DUSK: goal = 0.23 + 0.48 * (1.0-state.remaining/float(STATE.CONFIG.data.dusk_seconds))
		STATE.Phase.BLESSING,STATE.Phase.BUILD: goal = 0.56
		STATE.Phase.NIGHT,STATE.Phase.WON,STATE.Phase.LOST: goal = 1.0
	dark = lerpf(dark,goal,minf(delta*1.95,1))
	art.update_light(dark,elapsed)
	hero.position = art.at(state.hero,0.17 if absf(state.hero.x-state.river(state.hero.y)) < 2.6 and absf(state.hero.y)<1.55 else 0.01)
	hero.rotation.y = lerp_angle(hero.rotation.y,atan2(state.aim.x,state.aim.y),minf(delta*13,1))
	var moving := state.hero.distance_squared_to(last_hero) > 0.00005
	last_hero = state.hero
	stride += delta * (14 if moving else 4)
	var swing := sin(stride) * (0.65 if moving else 0.035)
	if parts.BodyRig:
		parts.BodyRig.position.y = 0.88 + absf(sin(stride))*0.11 if moving else 0.88 + sin(elapsed*2)*0.026
		parts.ArmL.rotation.x = swing * 0.62
		parts.ArmR.rotation.x = -1.35 * sin(state.attack_cooldown / 0.36 * PI) if state.attack_cooldown > 0 else -swing*0.5
		parts.LegL.rotation.x = -swing
		parts.LegR.rotation.x = swing
		parts.CloakRig.rotation.x = swing * 0.21 + (0.55 if state.dash_active > 0 else 0.1)
	camera.follow(state.hero, delta)
	for i in range(site_nodes.size()):
		site_nodes[i].visible = state.sites[i].amount > 0 and state.phase in [STATE.Phase.DAY,STATE.Phase.DUSK]
	for cell in building_nodes:
		var b: Dictionary = state.buildings[cell]
		var node := building_nodes[cell]
		node.visible = b.hp > 0
		if node.visible and b.level > 1:
			node.scale = Vector3(1,1.12,1)
	sync_enemies()
	var candidate := update_cursor()
	update_sightlines(delta)
	ui.update_ui(state,selected,candidate,paused,menu,marks,delta)

func ground_under_mouse() -> Vector2:
	return ground_at_screen(get_viewport().get_mouse_position())

func update_sightlines(delta: float) -> void:
	if not art.occlusion.is_due(delta):
		return
	var subjects := PackedVector3Array([hero.position + Vector3.UP * 0.4,
		hero.position + Vector3.UP * 1.15, hero.position + Vector3.UP * 1.85])
	if focused_site != null:
		subjects.append(focused_site.global_position + Vector3.UP * 0.75)
	for e: Dictionary in state.enemies:
		var height := 1.0
		if e.kind == "boss":
			height = 2.45
		elif e.kind == "brute":
			height = 1.45
		var point := art.at(e.pos, height)
		if camera.is_position_in_frustum(point):
			subjects.append(point)
	art.occlusion.update(camera.global_position, subjects)

func ground_at_screen(point: Vector2) -> Vector2:
	var from := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	var hit := from - ray * from.y / ray.y
	return Vector2(hit.x,hit.z)

func cell_under_mouse() -> Vector2i:
	return state.cell_at(ground_under_mouse())

func select_build(kind: int) -> void:
	if menu or paused or (kind >= 0 and not state.can_build()) or selected == kind:
		return
	selected = kind
	for child in ghost.get_children():
		ghost.remove_child(child)
		child.queue_free()
	if kind >= 0:
		var preview := art.building(kind)
		ghost.add_child(preview)
		for item: MeshInstance3D in preview.find_children("*","MeshInstance3D",true,false):
			item.material_override = ghost_material
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update_cursor() -> String:
	var can_inspect := state.can_build() and not paused and not menu
	var active := selected >= 0 and can_inspect
	ghost.visible = active
	grid.visible = active
	coverage.hide()
	refuge.visible = state.phase == STATE.Phase.DUSK
	var at_depot := state.hero.length() < 5 and state.load_size() > 0
	var site := state.nearby_site() if can_inspect and not active and not at_depot and state.phase == STATE.Phase.DAY else {}
	var target: SITE = null if site.is_empty() else site_nodes[state.sites.find(site)]
	focus_site(target)
	if active:
		hovered = cell_under_mouse()
		var span := int(STATE.CONFIG.data.buildings[selected].span)
		ghost.position = art.at(state.center(hovered,span), 0.06)
		var error := state.building_error(selected,hovered)
		ghost_material.albedo_color = Color("#7ef3aa82") if error.is_empty() else Color("#fa7c6487")
		if not error.is_empty():
			return error
		var info := show_coverage(selected, state.center(hovered, span), 1)
		return "可落成" if info.is_empty() else "可落成 · " + info
	if menu or paused:
		return ""
	if state.phase in [STATE.Phase.DAY,STATE.Phase.DUSK]:
		if at_depot:
			return "E   将背包物资交给烬火"
		if not site.is_empty():
			var detail := {"wood":"木材", "stone":"烬石", "thunder":"样本 · 增加夜潮",
				"nest":"消耗生命 · 削弱夜潮", "altar":"献祭生命 · 提升夜潮",
				"trade":"2 木材换烬石", "cache":"古老样本"}
			return "E   %s   /   %s" % [site.title, detail[site.kind]]
	if can_inspect:
		var b := state.occupying(cell_under_mouse())
		if not b.is_empty() and b.hp > 0:
			var info := show_coverage(b.kind, b.pos, b.level)
			if not info.is_empty():
				return "%s · %s" % [STATE.CONFIG.data.buildings[b.kind].name, info]
	return ""

func show_coverage(kind: int, center: Vector2, level: int) -> String:
	var radius := state.building_radius(kind, level)
	if radius <= 0:
		return ""
	coverage.position = art.at(center, 0.08)
	coverage.scale = Vector3(radius, 1, radius)
	coverage.show()
	return "%s %.1f 米" % ["共鸣半径" if kind == 4 else "射程", radius]

func focus_site(target: SITE) -> void:
	if focused_site == target:
		return
	if focused_site != null:
		focused_site.set_focused(false)
	focused_site = target
	if focused_site != null:
		focused_site.set_focused(true)

func make_grid() -> void:
	var surface := ImmediateMesh.new()
	var color := StandardMaterial3D.new()
	color.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	color.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	color.albedo_color = Color("#e5dc9b7a")
	surface.surface_begin(Mesh.PRIMITIVE_LINES,color)
	for x in range(-5,6):
		for z in range(-5,6):
			var p := Vector2(x,z)*STATE.CELL
			if p.length() > STATE.CAMP-0.65 or (absi(x)<=1 and absi(z)<=1):
				continue
			for corners in [[Vector2(-1,-1),Vector2(1,-1)],[Vector2(1,-1),Vector2(1,1)],
				[Vector2(1,1),Vector2(-1,1)],[Vector2(-1,1),Vector2(-1,-1)]]:
				surface.surface_add_vertex(art.at(p+corners[0],0.034))
				surface.surface_add_vertex(art.at(p+corners[1],0.034))
	surface.surface_end()
	grid.mesh = surface
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func make_refuge() -> void:
	var surface := ImmediateMesh.new()
	var color := art.material(Color("#edb76c"),0.5)
	surface.surface_begin(Mesh.PRIMITIVE_LINES,color)
	for i in range(144):
		if i % 3 == 2:
			continue
		for segment in [i,i+1]:
			var angle: float = TAU * segment / 144.0
			surface.surface_add_vertex(art.at(Vector2(cos(angle),sin(angle))*STATE.CAMP,0.07))
	surface.surface_end()
	refuge.mesh = surface
	refuge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func refresh() -> void:
	if selected >= 0 and not state.can_build():
		select_build(-1)
	if state.day != last_day:
		last_day = state.day
		focus_site(null)
		for node in site_nodes:
			node.queue_free()
		site_nodes.clear()
		for site: Dictionary in state.sites:
			site_nodes.append(site_visual(site))
	sync_buildings()

func site_visual(site: Dictionary) -> SITE:
	var node := SITE_SCENE.instantiate() as SITE
	node.position = art.at(site.pos)
	add_child(node)
	var tint := Color("#54c3c8") if site.kind in ["thunder","stone"] else (Color("#d999ec") if site.kind in ["altar","nest"] else Color("#d9ad66"))
	art.taper(node,Vector3(0,0.12,0),0.7,0.68,0.24,6,Color("#625744"))
	match site.kind:
		"wood":
			for i in range(3):
				var log_piece := art.taper(node,Vector3((i-1)*0.32,0.33+(0.18 if i==1 else 0.0),0),0.16,0.15,1.16,7,Color("#aa704b").lightened(i*0.07))
				log_piece.rotation.x = PI/2
				art.taper(node,log_piece.position+Vector3(0,0,0.58),0.13,0.13,0.025,7,Color("#dfb172")).rotation.x = PI/2
		"altar":
			art.taper(node,Vector3(0,0.41,0),0.50,0.37,0.45,5,Color("#8d8290"))
			art.taper(node,Vector3(0,0.91,0),0.25,0.04,0.65,5,tint,0.38)
		"nest":
			for i in range(7):
				var angle := TAU*i/7.0
				var briar := art.taper(node,Vector3(cos(angle)*0.41,0.40,sin(angle)*0.41),0.14,0.035,0.61,5,Color("#815f63"))
				briar.rotation.z = sin(angle)*0.65
			art.taper(node,Vector3(0,0.29,0),0.22,0.16,0.2,7,tint,0.8)
		"cache","trade":
			art.block(node,Vector3(0,0.34,0),Vector3(0.94,0.43,0.65),Color("#895d40"))
			art.block(node,Vector3(0,0.57,0),Vector3(1,0.15,0.70),Color("#ab7b4d"))
			art.block(node,Vector3(0,0.42,0.34),Vector3(0.17,0.21,0.05),tint)
			if site.kind == "trade":
				art.taper(node,Vector3(-0.71,0.34,0.23),0.24,0.24,0.48,9,Color("#b58458"))
		_:
			for i in range(3):
				var p := Vector3(-0.36+i*0.37,0.40+absf(1-i)*0.08,0.15*cos(i*2))
				art.taper(node,p,0.25,0.06,0.57+float(i%2)*0.36,5,tint,0.27).rotation.z = float(i-1)*0.29
	node.marker.text = site.title
	node.marker.modulate = tint.lightened(0.4)
	return node

func sync_buildings() -> void:
	for key in building_nodes.keys():
		if not state.buildings.has(key):
			building_nodes[key].queue_free()
			building_nodes.erase(key)
	for key: Vector2i in state.buildings:
		var b: Dictionary = state.buildings[key]
		var construction := building_nodes.get(key) as Node3D
		if construction == null:
			construction = art.building(b.kind)
			construction.position = art.at(b.pos)
			add_child(construction)
			building_nodes[key] = construction
			if b.kind != 0:
				art.occlusion.track(construction)
			construction.scale = Vector3(0.95,0.14,0.95)
			create_tween().tween_property(construction,"scale",Vector3.ONE,0.33).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if b.kind != 0:
			continue
		var links := construction.get_node_or_null("Links") as Node3D
		if links != null:
			construction.remove_child(links)
			links.queue_free()
		links = Node3D.new()
		links.name = "Links"
		construction.add_child(links)
		var east_west := wall_at(key+Vector2i.LEFT) or wall_at(key+Vector2i.RIGHT)
		var north_south := wall_at(key+Vector2i.UP) or wall_at(key+Vector2i.DOWN)
		construction.rotation.y = PI/2 if north_south and not east_west else 0.0
		if east_west and north_south:
			art.block(links,Vector3(0,0.97,0),Vector3(0.36,1.91,0.36),Color("#9a7045"))
			for offset in [Vector2i.UP,Vector2i.DOWN]:
				if wall_at(key+offset):
					for y in [0.78,1.23]:
						art.block(links,Vector3(0,y,offset.y*0.58),Vector3(0.19,0.19,1.03),Color("#674530"))
		art.occlusion.track(construction)

func wall_at(cell: Vector2i) -> bool:
	return state.buildings.has(cell) and state.buildings[cell].kind == 0

func sync_enemies() -> void:
	var live: Dictionary[int,bool] = {}
	for e: Dictionary in state.enemies:
		var id: int = e.id
		live[id] = true
		var node := enemy_nodes.get(id) as Node3D
		if node == null:
			node = enemy_visual(e.kind)
			enemy_nodes[id] = node
		node.position = art.at(e.pos, 0.11 + absf(sin(elapsed*9.5+id))*0.15)
		if e.kind == "boss":
			node.rotation.y = sin(elapsed*4) * 0.17
		if node is Sprite3D:
			var color: Color = node.get_meta("color")
			node.modulate = Color("#f3b791") if e.stun > 0.04 else color
	for id in enemy_nodes.keys():
		if not live.has(id):
			enemy_nodes[id].queue_free()
			enemy_nodes.erase(id)

func enemy_visual(kind: String) -> Node3D:
	if kind == "boss":
		var body := Node3D.new()
		add_child(body)
		var stone := Color("#535469")
		art.taper(body,Vector3(0,1.28,0),0.69,0.90,1.86,6,stone)
		art.taper(body,Vector3(0,2.5,0.17),0.64,0.41,0.83,7,stone.lightened(0.14))
		for side in [-1,1]:
			art.taper(body,Vector3(side*0.87,1.75,0),0.39,0.50,1.38,6,stone.darkened(0.18)).rotation.z = side*0.38
			art.taper(body,Vector3(side*0.45,0.40,0),0.33,0.36,0.84,6,stone)
			art.taper(body,Vector3(side*0.38,3.08,0.1),0.24,0.02,0.82,6,Color("#a66d50")).rotation.z = side*0.34
			art.block(body,Vector3(side*0.22,2.42,0.66),Vector3(0.14,0.10,0.08),Color("#ff984b")).material_override = art.material(Color("#ff984b"),2.0)
		art.taper(body,Vector3(0,1.49,0.705),0.33,0.12,0.55,5,Color("#ff8e55"),2.0).rotation.x = PI/2
		return body
	var sprite := Sprite3D.new()
	sprite.texture = SHADE
	sprite.pixel_size = 0.0042
	sprite.centered = false
	sprite.offset.x = -SHADE.get_width()*0.5
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.16
	sprite.shaded = false
	var tint := Color("#d7c3ff") if kind == "brute" else (Color("#e9d7b3") if kind == "runner" else Color.WHITE)
	sprite.scale = Vector3.ONE * (1.3 if kind == "brute" else (0.8 if kind == "runner" else 1.0))
	sprite.set_meta("color",tint)
	add_child(sprite)
	return sprite

func add_effect(origin: Vector2, target: Vector2, kind: String) -> void:
	var palette := {"gather":"e2c182","bank":"f2dc9d","build":"e3b367","arrow":"ffdc8d","ember":"ff8035",
		"guard":"f5ffe1","trap":"ffa542","dash":"fff0bf","strike":"fff2a3","hit":"ffd09e","enemy":"c573a3","death":"b99bbb","spawn":"937bbb"}
	var tint := Color(palette.get(kind,"ffca82"))
	var node := Node3D.new()
	add_child(node)
	if kind in ["arrow","strike","enemy","guard","dash"] and origin.distance_squared_to(target) > 0.02:
		var high := 3.02 if kind == "arrow" else 0.92
		art.beam(node,art.at(origin,high),art.at(target,0.8),0.12 if kind == "strike" else 0.063,tint)
	else:
		var base := art.at(target,0.15)
		for i in range(5):
			var angle := i*TAU/5.0
			var puff := art.taper(node,base,0.13,0.02,0.36,4,tint,0.72)
			var spread := 1.5 if kind in ["death","ember","trap"] else 0.62
			var end := base+Vector3(cos(angle)*spread,0.8+0.14*i,sin(angle)*spread)
			create_tween().tween_property(puff,"position",end,0.35).set_ease(Tween.EASE_OUT)
	var fade := create_tween()
	fade.tween_interval(0.11 if kind in ["arrow","enemy"] else 0.36)
	fade.tween_callback(node.queue_free)
	audio.play_cue(kind)
