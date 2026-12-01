extends SceneTree

const OUTPOST := preload("res://outpost.tscn")
const ANCHOR := Vector2i(2, -2)
var failures := 0
var field := SubViewport.new()

func _initialize() -> void:
	call_deferred("review")

func review() -> void:
	var size := Vector2i(2560, 1440) if "--1440" in OS.get_cmdline_user_args() else Vector2i(1920, 1080)
	root.borderless = true
	root.size = size
	await process_frame
	check(root.size == size, "requested drawable size")
	# Render the actual game and HUD at the window's resolution and UI scale.
	# A SubViewport receives our input without moving the desktop pointer.
	field.size = size
	field.size_2d_override = Vector2i(root.get_visible_rect().size)
	field.size_2d_override_stretch = true
	field.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(field)
	var display := TextureRect.new()
	display.texture = field.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	check(field.get_stretch_transform().is_equal_approx(root.get_stretch_transform()), "game viewport matches window scaling")
	for switches in range(3):
		var game = OUTPOST.instantiate()
		field.add_child(game)
		game.set_physics_process(false)
		await press_key(KEY_ENTER)
		await press_key(KEY_F)
		await press_key(KEY_2)
		var hero_xz: Vector2 = game.state.hero
		for step in range(switches):
			await press_key(KEY_V)
		var pitch := int(game.camera.PITCHES[game.camera.preset])
		check(pitch == [42, 35, 50][switches], "V selects the expected angle")
		check(game.state.hero == hero_xz, "changing angle preserves hero XZ")
		check(game.selected == 1 and game.state.can_build(), "arrow tower selected during preparation")

		var stock := Vector2i(game.state.wood, game.state.stone)
		var count: int = game.state.buildings.size()
		# Aim inside the cell, close to its boundary. Send window pixels through
		# Godot's input dispatch so the HUD can consume the click before gameplay.
		var point: Vector2 = Vector2(ANCHOR) * game.state.CELL + Vector2(0.85, -0.82)
		await point_at(game.camera, point)
		var grid_ink: ShaderMaterial = game.grid.material_override
		check(game.grid.visible and point.distance_to(grid_ink.get_shader_parameter("pointer_xz")) < 0.05,
			"grid fade follows the pointer inside the selected cell")
		var center: Vector2 = game.state.center(ANCHOR, 2)
		check(game.coverage.visible and game.coverage.position.is_equal_approx(game.art.at(center, 0.08))
			and is_equal_approx(game.coverage.scale.x, 10.0),
			"%d° preview at cell %s (picked %s): %s, center %s, radius %.2f" % [
				pitch, game.hovered, game.cell_under_mouse(), game.ui.hint.text, game.coverage.position, game.coverage.scale.x])
		if switches == 0:
			await capture_if_requested("build_coverage")
		await click_ground(game.camera, Vector2.ZERO)
		check(game.state.buildings.size() == count, "core footprint rejects the click")
		check(Vector2i(game.state.wood, game.state.stone) == stock, "rejected build keeps stock")
		check(not game.audio.players.has("build"), "rejected build stays silent")
		await point_at(game.camera, point)
		await click_ground(game.camera, point)
		var far_corner: Dictionary = game.state.occupying(ANCHOR + Vector2i.ONE)
		check(far_corner.get("cell") == ANCHOR and far_corner.get("kind") == 1,
			"2x2 arrow tower reaches the intended four cells")
		check(Vector2i(game.state.wood, game.state.stone) == stock - Vector2i(4, 2),
			"accepted build charges once")
		check(not game.coverage.visible, "occupied cell hides invalid preview range")
		await press_key(KEY_ESCAPE)
		await point_at(game.camera, Vector2(ANCHOR + Vector2i.ONE) * game.state.CELL)
		check(game.coverage.visible and game.coverage.position.is_equal_approx(game.art.at(center, 0.08)),
			"hovering another occupied cell resolves the same tower")
		await press_key(KEY_U)
		check(far_corner.level == 2 and is_equal_approx(game.coverage.scale.x, 11.0), "upgrade expands inspected radius")
		var voice: AudioStreamPlayer = game.audio.players.get("build")
		check(voice != null and voice.stream == game.audio.SAMPLES.build and game.audio.get_child_count() == 1,
			"construction and upgrade share one player and the imported place sound")
		print("%d deg / %s / target %s / placed %s" % [pitch, root.size, ANCHOR, far_corner.get("cell")])
		# Placement starts a one-shot. Let its playback finish before tearing down the scene.
		for sound: AudioStreamPlayer in game.audio.get_children():
			if sound.playing:
				await sound.finished
		game.queue_free()
		await process_frame
	await check_exploration_focus()
	print("Camera placement assertions: %d failure(s)." % failures)
	quit(1 if failures else 0)

func press_key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		field.push_input(event)
		await process_frame

func click_ground(camera: Camera3D, xz: Vector2) -> void:
	var point := root.get_stretch_transform() * camera.unproject_position(Vector3(xz.x, 0, xz.y))
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		field.push_input(event)
		await process_frame

func point_at(camera: Camera3D, xz: Vector2) -> void:
	var target := camera.unproject_position(Vector3(xz.x, 0, xz.y))
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_stretch_transform() * target
	motion.global_position = motion.position
	field.push_input(motion)
	await RenderingServer.frame_post_draw
	check(field.get_mouse_position().distance_to(target) <= 1.0, "hover at the projected ground position")

func check_exploration_focus() -> void:
	var game = OUTPOST.instantiate()
	field.add_child(game)
	await press_key(KEY_ENTER)
	var index: int = game.state.sites.find_custom(func(site: Dictionary) -> bool: return site.kind == "altar")
	var altar = game.site_nodes[index]
	var mesh: MeshInstance3D = altar.find_children("*", "MeshInstance3D", false, false)[0]
	var original := mesh.material_override
	var approach: Vector2 = game.state.sites[index].pos + Vector2(1.42, -1.02)
	check(not game.ui.interaction.visible and altar.find_children("*", "Label3D", true, false).is_empty(),
		"no floating labels or prompts from a distant site")
	game.state.hero = approach
	game.camera.snap_to(game.state.hero)
	await create_timer(0.45).timeout
	check(game.focused_site == altar and mesh.material_overlay == altar.focus_material and game.ui.interaction.visible
		and game.ui.interaction_action.text == altar.action_text and game.ui.interaction_detail.text.contains("15"),
		"focused altar shows its action, cost and outline")
	await press_key(KEY_E)
	await create_timer(0.15).timeout
	check(game.ui.interaction_key.fraction > 0 and game.ui.interaction_key.fraction < 1
		and game.state.pack.z == 0 and game.state.hero_hp == 100, "collect ring advances before spending health or receiving items")
	await capture_if_requested("focus_altar")
	game.state.hero = Vector2(0, 4)
	await create_timer(0.55).timeout
	check(game.focused_site == null and game.gathering_site == null and not game.ui.interaction.visible
		and game.state.pack.z == 0 and game.state.hero_hp == 100, "leaving before ring completion cancels the exchange")
	game.state.hero = approach
	await process_frame
	await press_key(KEY_E)
	await press_key(KEY_E)
	await create_timer(0.68).timeout
	check(game.focused_site == null and not altar.visible and not game.ui.interaction.visible
		and mesh.material_override == original and mesh.material_overlay == null, "depleted site drops its prompt and outline")
	check(game.state.pack.z == 2 and game.ui.vitals.current == Vector2(210, 85),
		"double tap spends health and awards two samples exactly once; HUD reflects that cost")
	game.state.hero = Vector2(0, 4)
	await process_frame
	await press_key(KEY_E)
	var voice: AudioStreamPlayer = game.audio.players.get("bank")
	check(voice != null and voice.stream == game.audio.SAMPLES.bank and game.state.samples == 2,
		"successful deposit uses the imported bank cue")
	for sound: AudioStreamPlayer in game.audio.get_children():
		if sound.playing:
			await sound.finished
	game.queue_free()
	await process_frame

func capture_if_requested(stem: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../output/camera").simplify_path()
	var image := field.get_texture().get_image()
	check(DirAccess.make_dir_recursive_absolute(folder) == OK and image.save_png(folder.path_join(stem + ".png")) == OK,
		"write screenshot " + stem)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("Camera placement: ", message)
