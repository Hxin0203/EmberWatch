extends SceneTree

const OUTPOST = preload("res://outpost.tscn")
const STATE = preload("res://run_state.gd")
const NIGHT_TICKS := 468
const HERO_XZ := Vector2(3.8, -2.8)

var game
var folder := ProjectSettings.globalize_path("res://../output/camera").simplify_path()
var failures := PackedStringArray()
var metrics := {}

func _initialize() -> void:
	call_deferred("review")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("CAMERA CHECK: ", message)

func review() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			folder = arg.trim_prefix("--output-dir=")
			if not folder.is_absolute_path():
				printerr("--output-dir requires an absolute path")
				quit(1)
				return
	var large := "--1440" in OS.get_cmdline_user_args()
	var target := Vector2i(2560, 1440) if large else Vector2i(1920, 1080)
	root.borderless = true
	root.size = target
	await process_frame
	var io := DirAccess.make_dir_recursive_absolute(folder)
	if io != OK:
		printerr("Cannot create camera evidence directory: ", error_string(io))
		quit(1)
		return

	# Advance the production simulation before attaching its presentation.
	# All three exposures share this exact state, pose, light and camera aim.
	var sim := STATE.new(1947)
	sim.hero = HERO_XZ
	sim.aim = Vector2(0.42, 1.0).normalized()
	sim.start_night()
	for tick in range(NIGHT_TICKS):
		sim.tick(1.0 / 60.0, Vector2.ZERO)
	game = OUTPOST.instantiate()
	game.state = sim
	game.menu = false
	game.last_hero = sim.hero
	game.elapsed = NIGHT_TICKS / 60.0
	game.dark = 1.0
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await create_timer(0.55).timeout  # Initial tower construction tween.
	check(sim.enemies.size() >= 2, "the comparison needs both near and distant enemies")
	metrics = {"resolution": [target.x, target.y], "gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "night_ticks": NIGHT_TICKS,
		"hero_xz": [sim.hero.x, sim.hero.y], "enemy_xz": [], "presets": []}
	for e: Dictionary in sim.enemies:
		metrics.enemy_xz.append([e.pos.x, e.pos.y])
	for index in range(3):
		game.camera.set_preset(index)
		settle_occlusion()
		var pitch: int = int(game.camera.PITCHES[index])
		var measured := rad_to_deg(asin(game.camera.global_basis.z.normalized().y))
		check(absf(measured - pitch) < 0.01, "optical axis pitch %d" % pitch)
		for world in [Vector2(4, -6), Vector2(-4, 4), Vector2(0, 0)]:
			var projected: Vector2 = game.camera.unproject_position(Vector3(world.x, 0, world.y))
			var picked: Vector2 = game.ground_at_screen(projected)
			check(picked.distance_to(world) < 0.001 and sim.cell_at(picked) == sim.cell_at(world), "ground pick %d" % pitch)
		var visible_count := 0
		for e: Dictionary in sim.enemies:
			if game.camera.is_position_in_frustum(game.art.at(e.pos, 1.0)):
				visible_count += 1
		var bounds := model_pixels(game.hero)
		var tower_bounds := model_pixels(game.building_nodes[Vector2i(-3, -2)])
		var view := root.get_visible_rect().size
		var far_ground: Vector2 = game.ground_at_screen(view * Vector2(0.5, 0.16))
		var near_ground: Vector2 = game.ground_at_screen(view * Vector2(0.5, 0.82))
		metrics.presets.append({"degrees": measured, "hero_px": rect_values(bounds),
			"tower_px": rect_values(tower_bounds), "enemies_in_frustum": visible_count,
			"ground_depth_m": snappedf(far_ground.distance_to(near_ground), 0.01)})
		if not large or index == 1:
			var frame: Image = await exposure()
			check(frame.get_size() == target, "readback dimensions %d: got %s" % [pitch, frame.get_size()])
			var name := "preset_%d%s.png" % [pitch, "_1440" if large else ""]
			check(frame.save_png(folder.path_join(name)) == OK, "write " + name)

	game.camera.set_preset(1)
	if not large:
		await check_switch()
	await measure_gameplay()
	if not large:
		await capture_light()
		await check_foreground()
	metrics["failures"] = failures
	var report_name := "run_%d.json" % target.y
	var report := FileAccess.open(folder.path_join(report_name), FileAccess.WRITE)
	if report == null:
		check(false, "write " + report_name)
	else:
		report.store_string(JSON.stringify(metrics, "\t") + "\n")
		report.close()
	print("Camera review ", target, " / failures ", failures.size(), " / ", metrics["performance"])
	# Rendering stops immediately after the sample. Let the audio mixer finish
	# the last combat cue before destroying the tree and its playback resources.
	for voice: AudioStreamPlayer in game.audio.get_children():
		if voice.playing:
			await voice.finished
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func settle_occlusion() -> void:
	for step in range(game.art.occlusion.OPACITY.size()):
		game.update_sightlines(0.1)

func exposure() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func model_pixels(model: Node3D) -> Rect2:
	var result := Rect2()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for corner in range(8):
			var p := mesh.to_global(mesh.get_aabb().get_endpoint(corner))
			var pixel: Vector2 = root.get_stretch_transform() * game.camera.unproject_position(p)
			result = Rect2(pixel, Vector2.ZERO) if first else result.expand(pixel)
			first = false
	return result

func rect_values(rect: Rect2) -> Array:
	return [roundi(rect.position.x), roundi(rect.position.y), roundi(rect.size.x), roundi(rect.size.y)]

func check_switch() -> void:
	var original: Vector2 = game.state.hero
	for index in [2, 0, 1]:
		for down in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = KEY_V
			event.pressed = down
			Input.parse_input_event(event)
			await process_frame
		check(game.camera.preset == index and game.state.hero == original, "keyboard V cycles without moving the hero")

func measure_gameplay() -> void:
	game.set_process(true)
	game.set_physics_process(true)
	for warmup in range(45):
		await RenderingServer.frame_post_draw
	var times := PackedFloat64Array()
	var start := Time.get_ticks_usec()
	var previous := start
	while times.size() < 300 or previous - start < 3000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - previous) / 1000.0)
		previous = now
	var fps := times.size() * 1000000.0 / (previous - start)
	times.sort()
	metrics["performance"] = {"frames": times.size(), "fps_mean": snappedf(fps, 0.1),
		"frame_p50_ms": snappedf(times[ceili(times.size() * 0.50) - 1], 0.01),
		"frame_p95_ms": snappedf(times[ceili(times.size() * 0.95) - 1], 0.01),
		"draw_calls_last_frame": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"vsync_mode": DisplayServer.window_get_vsync_mode()}
	game.set_process(false)
	game.set_physics_process(false)

func capture_light() -> void:
	game.state = STATE.new(1947)
	game.state.hero = HERO_XZ
	game.state.aim = Vector2(0.42, 1.0).normalized()
	game.last_hero = HERO_XZ
	game.connect_state()
	game.last_day = 0
	game.refresh()
	game.camera.snap_to(HERO_XZ)
	for period in ["day", "dusk"]:
		if period == "dusk":
			game.state.tick(float(STATE.CONFIG.data.day_seconds), Vector2.ZERO)
			game.state.tick(float(STATE.CONFIG.data.dusk_seconds) * 0.5, Vector2.ZERO)
		game.update_presentation(1.0)
		settle_occlusion()
		await create_timer(0.6).timeout
		var frame: Image = await exposure()
		check(frame.save_png(folder.path_join("lighting_%s.png" % period)) == OK, "light " + period)

func check_foreground() -> void:
	game.state.enemies.clear()
	game.state.phase = STATE.Phase.DAY
	game.state.remaining = 60.0
	game.camera.set_preset(1)
	var tower: Node3D = game.building_nodes[Vector2i(-3, -2)]
	var pine: Node3D
	var best := INF
	for node in game.art.get_children():
		if not (node is Node3D and str(node.name).begins_with("Pine")):
			continue
		if game.art.occlusion.blockers[node.get_instance_id()].bounds.size.y < 4.6:
			continue
		var d: float = node.position.distance_to(Vector3(8, 0, 13))
		if d < best:
			best = d
			pine = node
	if pine == null:
		check(false, "forest occluder exists")
		return
	metrics["obstruction"] = {}
	for model: Node3D in [tower, pine]:
		var name := "tower" if model == tower else "pine"
		var back: Vector3 = game.camera.global_basis.z
		var distance := 2.9 if model == tower else 2.2
		var point := Vector2(model.position.x, model.position.z) - Vector2(back.x, back.z).normalized() * distance
		game.state.hero = point
		game.camera.snap_to(point)
		game.update_presentation(1.0)
		var sight = game.art.occlusion
		for step in range(sight.OPACITY.size()):
			sight.update(game.camera.global_position, PackedVector3Array())
		check(sight.fading.is_empty(), "material restoration " + name)
		var before: Image = await exposure()
		settle_occlusion()
		var local_count := 0
		for fade in sight.fading.values():
			if model.is_ancestor_of(fade.mesh):
				local_count += 1
		check(local_count > 0, "foreground responds to hero behind " + name)
		var after: Image = await exposure()
		var center := Vector2i(model_pixels(game.hero).get_center())
		var crop := Rect2i(center - Vector2i(270, 175), Vector2i(540, 350))
		var pair := Image.create_empty(crop.size.x * 2, crop.size.y, false, after.get_format())
		pair.blit_rect(before, crop, Vector2i.ZERO)
		pair.blit_rect(after, crop, Vector2i(crop.size.x, 0))
		check(pair.save_png(folder.path_join("occlusion_" + name + ".png")) == OK, "write obstruction pair")
		metrics.obstruction[name] = {"faded_pieces": local_count, "actor_xz": [point.x, point.y]}
	check_enemy_cover(pine)

func check_enemy_cover(pine: Node3D) -> void:
	var origin := Vector2(pine.position.x, pine.position.z)
	game.state.hero = origin + Vector2(5.0, -4.0)
	game.camera.snap_to(game.state.hero)
	var towards_camera := (Vector2(game.camera.position.x, game.camera.position.z) - origin).normalized()
	game.state.day = 4
	for kind in ["brute", "boss"]:
		game.state.start_night()
		game.state.spawned = 3 if kind == "brute" else game.state.wave_count() - 1
		game.state.spawn()
		var e: Dictionary = game.state.enemies.back()
		e.pos = origin - towards_camera * 1.6
		check(e.kind == kind, "spawn " + kind)
		game.update_presentation(1.0)
		settle_occlusion()
		var covered := false
		for fade in game.art.occlusion.fading.values():
			covered = covered or pine.is_ancestor_of(fade.mesh)
		check(covered, "pine yields to " + kind)
		game.state.enemies.clear()
		game.update_presentation(1.0)
		settle_occlusion()
		var restored := true
		for fade in game.art.occlusion.fading.values():
			restored = restored and not pine.is_ancestor_of(fade.mesh)
		check(restored, "pine restores after " + kind + " leaves")
		metrics.obstruction[kind] = {"tree_faded": covered, "tree_restored": restored}
