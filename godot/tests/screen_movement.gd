extends SceneTree

const OUTPOST = preload("res://outpost.tscn")
const ORIGIN := Vector2(3.5, 5.0)
const AXES := {KEY_D: Vector2.RIGHT, KEY_S: Vector2.DOWN, KEY_A: Vector2.LEFT, KEY_W: Vector2.UP}

var game
var failed := false
var max_error := 0.0
var samples := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("Movement: ", message)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func position_on_screen() -> Vector2:
	return game.camera.unproject_position(game.hero.global_position)

func run() -> void:
	game = OUTPOST.instantiate()
	root.add_child(game)
	key(KEY_ENTER, true)
	key(KEY_ENTER, false)
	await physics_frame
	check(not game.menu, "Enter starts a real game")
	check(game.camera.preset == 1 and absf(game.camera.global_basis.z.x) < 0.0001, "default faces north")
	check(is_physics_interpolation_enabled() and game.hero.is_physics_interpolated_and_enabled(), "3D interpolation active on the player")
	check(not game.camera.is_physics_interpolated_and_enabled(), "render camera avoids double interpolation")
	check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED, "window uses VSync")
	for camera_index in range(3):
		for off_center in [false, true]:
			game.set_process(not off_center)
			for code: Key in AXES:
				game.state.hero = ORIGIN
				game.reset_player_view()
				if off_center:
					game.camera.snap_to(ORIGIN + Vector2(2.8, -1.7))
				await physics_frame
				var first := position_on_screen()
				key(code, true)
				for tick in range(8):
					await physics_frame
				key(code, false)
				var displacement := position_on_screen() - first
				var error := absf(rad_to_deg(displacement.angle_to(AXES[code])))
				max_error = maxf(max_error, error)
				samples += 1
				print("pitch=%d off_center=%s key=%s direction_error_deg=%.4f displacement_px=%.2f" % [
					game.camera.PITCHES[game.camera.preset], off_center, OS.get_keycode_string(code), error, displacement.length()])
				check(displacement.length() > 2 and error < 1.0, "screen travel " + OS.get_keycode_string(code))
		key(KEY_V, true)
		key(KEY_V, false)
		await physics_frame
	game.set_process(true)
	game.state.hero = ORIGIN
	game.reset_player_view()
	key(KEY_D, true)
	await physics_frame
	await physics_frame
	var interpolated_samples := 0
	var repeated_physics_steps := 0
	var last_tick := -1
	var last_x := -INF
	var largest_backstep := 0.0
	for frame in range(45):
		await RenderingServer.frame_post_draw
		var x: float = game.hero.get_global_transform_interpolated().origin.x
		if Engine.get_physics_frames() == last_tick:
			repeated_physics_steps += 1
			if x - last_x > 0.00001:
				interpolated_samples += 1
		largest_backstep = maxf(largest_backstep, last_x - x)
		last_tick = Engine.get_physics_frames()
		last_x = x
	key(KEY_D, false)
	check(largest_backstep < 0.0001, "interpolated travel stays monotone")
	if repeated_physics_steps >= 3:
		check(interpolated_samples > 0, "player advances between fixed steps")
	print("movement_cases=%d max_error_deg=%.4f between_tick_frames=%d advancing_between_ticks=%d largest_backstep_m=%.6f vsync_mode=%d interpolation=%s" % [
		samples, max_error, repeated_physics_steps, interpolated_samples, largest_backstep,
		DisplayServer.window_get_vsync_mode(), is_physics_interpolation_enabled()])
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
