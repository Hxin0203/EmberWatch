extends Node3D

const STATE = preload("res://run_state.gd")
const ART = preload("res://outpost_art.gd")
const HUD = preload("res://hud.gd")
const ACTOR = preload("res://actor_art.gd")
const FEEDBACK = preload("res://combat_feedback.gd")
const CAMERA = preload("res://camera_rig.gd")
const PLAYER = preload("res://player.gd")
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
var hero := PLAYER.new()
var feedback := FEEDBACK.new()
var building_nodes: Dictionary[Vector2i, Node3D] = {}
var enemy_nodes: Dictionary[int, ACTOR] = {}
var site_nodes: Array[SITE] = []
var focused_site: SITE
const GATHER_SECONDS := 0.55
var gathering_site: SITE
var gather_time := 0.0
var grid := MeshInstance3D.new()
var ghost := Node3D.new()
var ghost_material := StandardMaterial3D.new()
var hovered := Vector2i(99,99)
var selected := -1
var menu := true
var paused := false
var marks := 0
var elapsed := 0.0
var dark := 0.0
var last_day := 0

func _ready() -> void:
	configure_input()
	var save := ConfigFile.new()
	if save.load(Save) == OK:
		marks = maxi(0,int(save.get_value("progress","ashes",0)))
	add_child(art)
	art.setup(state)
	hero.name = "Keeper"
	add_child(hero)
	add_child(feedback)
	reset_player_view()
	add_child(grid)
	add_child(ghost)
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.no_depth_test = true
	make_grid()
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
	sync_enemies(0.0)
	update_presentation(1.0)

func connect_state() -> void:
	state.changed.connect(refresh)
	state.notice.connect(ui.show_notice)
	state.effect.connect(add_effect)
	state.enemy_hit.connect(on_enemy_hit)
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
	return hero.movement(camera)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_preset"):
		camera.set_preset((camera.preset + 1) % camera.PITCHES.size())
		ui.show_notice("%s · 俯角 %d°" % ["正北" if camera.preset == 1 else "斜视", int(camera.PITCHES[camera.preset])])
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
		request_interaction()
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
		reset_player_view()
	menu = false

func record_outcome(won: bool) -> void:
	marks += maxi(1,state.day - 1) + (5 if won else 0)
	var save := ConfigFile.new()
	save.set_value("progress","ashes",marks)
	if save.save(Save) != OK:
		ui.show_notice("灰烬记录写入失败")

func _physics_process(delta: float) -> void:
	if not menu and not paused:
		var before := state.hero
		var previous_day := state.day
		state.tick(delta, move_input())
		tick_site_interaction(delta)
		# A new dawn or a forced retreat can teleport the simulation to camp.
		if previous_day != state.day or before.distance_squared_to(state.hero) > 4.0:
			reset_player_view()
		else:
			hero.update_pose(state, delta)
		sync_enemies(delta)

func reset_player_view() -> void:
	hero.update_pose(state, 0.0, true)
	camera.snap_to(state.hero)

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
	var dusk := state.phase == STATE.Phase.DUSK
	var mist_progress := 1.0 - state.remaining / float(STATE.CONFIG.data.dusk_seconds) if dusk else 0.0
	art.update_light(dark, elapsed, dusk, mist_progress)
	camera.follow(hero, delta)
	for i in range(site_nodes.size()):
		site_nodes[i].visible = state.sites[i].amount > 0 and state.phase in [STATE.Phase.DAY,STATE.Phase.DUSK]
	for cell in building_nodes:
		var b: Dictionary = state.buildings[cell]
		var node := building_nodes[cell]
		node.visible = b.hp > 0
		if node.visible and b.level > 1:
			node.scale = Vector3(1,1.12,1)
	var candidate := update_cursor()
	update_sightlines(delta)
	ui.update_ui(state,selected,candidate,paused,menu,marks,delta)

func ground_under_mouse() -> Vector2:
	return ground_at_screen(get_viewport().get_mouse_position())

func update_sightlines(delta: float) -> void:
	if not art.occlusion.is_due(delta):
		return
	var rendered := hero.get_global_transform_interpolated().origin
	var subjects := PackedVector3Array([rendered + Vector3.UP * 0.4,
		rendered + Vector3.UP * 1.15, rendered + Vector3.UP * 1.85])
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
	var at_depot := state.hero.length() < 5 and state.load_size() > 0
	var target := available_site()
	focus_site(target)
	if target != null:
		ui.show_interaction(camera.unproject_position(target.prompt_anchor.global_position),
			target.action_text, target.detail_text, gather_time / GATHER_SECONDS)
	elif not menu and not paused and not active and at_depot and state.phase in [STATE.Phase.DAY, STATE.Phase.DUSK]:
		var core_anchor := Vector3(0, 2.25, 0)
		if camera.is_position_in_frustum(core_anchor):
			ui.show_interaction(camera.unproject_position(core_anchor), "交付背包", "烬火核心", 0)
		else:
			ui.interaction.hide()
	else:
		ui.interaction.hide()
	if active:
		var ground := ground_under_mouse()
		(grid.material_override as ShaderMaterial).set_shader_parameter("pointer_xz", ground)
		hovered = state.cell_at(ground)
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
	if gathering_site != target:
		gathering_site = null
		gather_time = 0
	if focused_site == target:
		return
	if focused_site != null:
		focused_site.set_focused(false)
	focused_site = target
	if focused_site != null:
		focused_site.set_focused(true)

func available_site() -> SITE:
	if menu or paused or selected >= 0 or state.phase != STATE.Phase.DAY:
		return null
	var site := state.nearby_site()
	return null if site.is_empty() else site_nodes[state.sites.find(site)]

func request_interaction() -> void:
	if menu or paused or selected >= 0:
		return
	if state.hero.length() < 5 and state.load_size() > 0:
		state.interact()
		return
	var target := available_site()
	if target != null and gathering_site == null:
		gathering_site = target
		gather_time = 0.0

func tick_site_interaction(delta: float) -> void:
	if gathering_site == null:
		return
	if available_site() != gathering_site:
		gathering_site = null
		gather_time = 0.0
		return
	gather_time += delta
	if gather_time >= GATHER_SECONDS:
		gathering_site = null
		gather_time = 0.0
		state.interact()

func make_grid() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2 * STATE.CAMP + STATE.CELL)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://assets/shaders/build_grid.gdshader")
	ink.set_shader_parameter("cell_size", STATE.CELL)
	ink.set_shader_parameter("camp_limit", STATE.CAMP - 0.65)
	grid.mesh = plane
	grid.position.y = 0.04
	grid.material_override = ink
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	node.configure(site)
	art.merge_decor(node)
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

func sync_enemies(delta: float = 0.0) -> void:
	var live: Dictionary[int, bool] = {}
	for enemy: Dictionary in state.enemies:
		var id: int = enemy.id
		live[id] = true
		var actor: ACTOR = enemy_nodes.get(id)
		var fresh := actor == null
		if fresh:
			actor = ACTOR.new()
			actor.setup(enemy.kind)
			add_child(actor)
			enemy_nodes[id] = actor
		var previous := Vector2(actor.position.x, actor.position.z)
		var facing: Vector2 = enemy.facing
		var heading := atan2(facing.x, facing.y)
		actor.position = art.at(enemy.pos, state.ground_height(enemy.pos))
		actor.rotation.y = heading if fresh else lerp_angle(actor.rotation.y, heading, 1.0 - exp(-14.0 * delta))
		actor.pose_enemy(enemy, delta, 0.0 if fresh else previous.distance_to(enemy.pos))
		if fresh:
			actor.reset_physics_interpolation()
	for id in enemy_nodes.keys():
		if not live.has(id):
			enemy_nodes[id].queue_free()
			enemy_nodes.erase(id)

func on_enemy_hit(id: int, point: Vector2, amount: float) -> void:
	if enemy_nodes.has(id):
		enemy_nodes[id].impact()
	feedback.damage(point, amount)

func add_effect(origin: Vector2, target: Vector2, kind: String) -> void:
	feedback.cue(origin, target, kind)
	audio.play_cue(kind)
