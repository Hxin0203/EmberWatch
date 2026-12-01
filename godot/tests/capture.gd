extends SceneTree

const OUTPOST = preload("res://outpost.tscn")

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game = OUTPOST.instantiate()
	root.add_child(game)
	root.size = Vector2i(1440,900)
	var target := ProjectSettings.globalize_path("res://build/evidence")
	DirAccess.make_dir_recursive_absolute(target)
	await create_timer(0.55).timeout
	await frame(target,"title")
	press(KEY_ENTER)
	await create_timer(0.45).timeout
	drive(KEY_D,true)
	drive(KEY_S,true)
	await create_timer(0.83).timeout
	drive(KEY_D,false)
	drive(KEY_S,false)
	if not check(game.state.hero.x > 2 and game.state.hero.y > 7, "WASD did not move the hero"):
		return
	game.state.hero = Vector2(4,15)
	press(KEY_E)
	await create_timer(game.GATHER_SECONDS + 0.12).timeout
	if not check(game.state.pack.z == 1,"E did not gather at the cache"):
		return
	await frame(target,"expedition")
	game.state.hero = Vector2(0,4)
	press(KEY_E)
	press(KEY_F)
	await create_timer(0.35).timeout
	if not check(game.state.offers.size() == 3,"F did not open the blessing cards"):
		return
	await frame(target,"blessing")
	press(KEY_1)
	press(KEY_2)
	await create_timer(0.25).timeout
	var anchor: Vector2i = Vector2i(2,-3)
	var mouse: Vector2 = root.get_stretch_transform() * game.camera.unproject_position(Vector3(4,0,-6))
	root.warp_mouse(mouse)
	await create_timer(0.3).timeout
	await frame(target,"build")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = root.get_stretch_transform() * game.camera.unproject_position(Vector3(4,0,-6))
	click.global_position = click.position
	Input.parse_input_event(click)
	await create_timer(0.23).timeout
	if not check(game.state.buildings.has(anchor),"Mouse placement did not reach the intended snapped cell"):
		return
	press(KEY_F)
	game.state.hero = Vector2(0,-6)
	await create_timer(5.9).timeout
	if not check(game.state.spawned > 0 and game.enemy_nodes.size() > 0,"No enemy entered the desktop scene"):
		return
	await frame(target,"night")
	print("Desktop capture passed: movement, exploration, deposit, blessing, pointer placement, night.")
	quit()

func frame(folder: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if picture.save_png(folder.path_join(name+".png")) != OK:
		printerr("Could not save " + name)
		quit(1)

func drive(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)

func press(key: Key) -> void:
	drive(key,true)
	drive(key,false)

func check(value: bool, reason: String) -> bool:
	if not value:
		printerr(reason)
		quit(1)
	return value
