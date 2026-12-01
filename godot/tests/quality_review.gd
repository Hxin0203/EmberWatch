extends SceneTree

const OUTPOST = preload("res://outpost.tscn")
const STATE = preload("res://run_state.gd")
const BUDGET := 250
const SEED := 1947

var game
var folder := ProjectSettings.globalize_path("res://../output/field_review").simplify_path()
var failures := PackedStringArray()
var photos := {}
var last_shot := -1000
var shot_count := 0
var arrow_flight := 0.0

func _initialize() -> void:
	call_deferred("review")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("Field review: ", message)

func review() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			folder = arg.trim_prefix("--output-dir=")
	root.borderless = true
	root.size = Vector2i(2560, 1440) if "--1440" in OS.get_cmdline_user_args() else Vector2i(1920, 1080)
	await process_frame
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Cannot open screenshot directory: ", folder)
		quit(1)
		return
	var sim := STATE.new(SEED)
	sim.hero = Vector2(-3.6, 3.2)
	sim.aim = Vector2(0.55, 1).normalized()
	game = OUTPOST.instantiate()
	game.state = sim
	root.add_child(game)
	game.start()
	await wait_draws(42)
	check(game.art.find_children("*", "GPUParticles3D", true, false).size() >= 2, "flames and embers in the active scene")
	check(game.art.find_children("*", "MultiMeshInstance3D", true, false).size() >= 4, "landscape is instanced")
	check(game.art.find_children("*", "CollisionShape3D", true, false).is_empty(), "decoration cannot bump the player")
	await photo("day_camp")
	await border_survey()
	# Enter dusk via the same transition as a normal exploration timer.
	game.camera.set_preset(1)
	sim.hero = Vector2(-6.5, 4.8)
	sim.aim = sim.hero.direction_to(Vector2.ZERO)
	game.reset_player_view()
	sim.remaining = 0.02
	for i in range(4):
		await physics_frame
	check(sim.phase == STATE.Phase.DUSK, "day timer reached dusk")
	sim.remaining = 2.5
	await wait_draws(33)
	check(absf(game.art.sun.rotation_degrees.x + 18.0) < 0.1, "dusk sun altitude")
	await photo("dusk_mist")
	await remove_game()
	# Use a late-game wave fixture. The production spawner, movement, hits,
	# tower targeting and projectiles run normally after the night starts.
	sim = STATE.new(SEED)
	sim.day = 4
	sim.begin_day()
	sim.hero = Vector2(-3.4, 1.9)
	sim.aim = Vector2(-0.74, -0.68).normalized()
	sim.start_build()
	sim.start_night()
	game = OUTPOST.instantiate()
	game.state = sim
	game.dark = 1.0
	game.menu = false
	root.add_child(game)
	sim.finished.disconnect(game.record_outcome)
	sim.effect.connect(on_effect)
	var best_score := 0
	var readable_species := 0
	var peak_calls := 0
	var call_samples: Array[int] = []
	var frame_times: Array[float] = []
	var previous_us := Time.get_ticks_usec()
	var start_tick := Engine.get_physics_frames()
	while sim.phase == STATE.Phase.NIGHT and Engine.get_physics_frames() - start_tick < 2400:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if Engine.get_physics_frames() - start_tick > 60:
			call_samples.append(draws())
			frame_times.append((now - previous_us) / 1000.0)
		previous_us = now
		var shot_age := Engine.get_physics_frames() - last_shot
		if shot_age >= 6 and shot_age / 60.0 < arrow_flight and sim.phase == STATE.Phase.NIGHT:
			var clear := framed_enemies()
			var kinds := {}
			for enemy: Dictionary in clear:
				kinds[enemy.kind] = true
			var score := 10 * kinds.size() + mini(clear.size(), 9)
			if score > best_score:
				best_score = score
				readable_species = kinds.size()
				save_frame("night_3d_enemies")
				photos.night_3d_enemies.framed_species = kinds.keys()
				photos.night_3d_enemies.arrow_age_ticks = shot_age
				previous_us = Time.get_ticks_usec()
	check(readable_species >= 3 and shot_count > 0, "night image includes a real arrow shot and multiple unobscured species")
	check(game.find_children("*", "Sprite3D", true, false).is_empty(), "combat actors are three dimensional")
	call_samples.sort()
	frame_times.sort()
	if not call_samples.is_empty():
		peak_calls = call_samples.back()
	check(peak_calls > 0 and peak_calls <= BUDGET, "live night draw-call peak: %d" % peak_calls)
	var report := {"engine": Engine.get_version_info().string, "gpu": RenderingServer.get_video_adapter_name(),
		"resolution": [root.size.x, root.size.y], "seed": SEED, "renderer": RenderingServer.get_current_rendering_method(),
		"vsync_mode": DisplayServer.window_get_vsync_mode(), "physics_interpolation": is_physics_interpolation_enabled(),
		"physics_hz": Engine.physics_ticks_per_second, "frames": photos, "night_live_samples": call_samples.size(),
		"night_peak_draw_calls": peak_calls, "night_arrows": shot_count, "failures": failures}
	if not frame_times.is_empty():
		report.night_p95_frame_ms = snappedf(frame_times[ceili(frame_times.size() * 0.95) - 1], 0.01)
		report.night_p95_draw_calls = call_samples[ceili(call_samples.size() * 0.95) - 1]
	await remove_game()
	report.crowded_wave = await crowded_wave()
	report.failures = failures
	var out := FileAccess.open(folder.path_join("render_%d.json" % root.size.y), FileAccess.WRITE)
	if out:
		out.store_line(JSON.stringify(report, "\t"))
		out.close()
	else:
		check(false, "write render report")
	print(JSON.stringify(report))
	await remove_game()
	quit(0 if failures.is_empty() else 1)

func draws() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

func wait_draws(count: int) -> void:
	for _frame in range(count):
		await RenderingServer.frame_post_draw

func visible_species() -> Array:
	var kinds := {}
	for enemy: Dictionary in game.state.enemies:
		if game.camera.is_position_in_frustum(game.art.at(enemy.pos, 1.0)):
			kinds[enemy.kind] = true
	return kinds.keys()

func framed_enemies() -> Array[Dictionary]:
	var clear: Array[Dictionary] = []
	var view: Vector2 = game.get_viewport().get_visible_rect().size
	var area := Rect2(view * Vector2(0.06, 0.17), view * Vector2(0.88, 0.67))
	var centers := PackedVector2Array([game.camera.unproject_position(game.hero.global_position + Vector3.UP)])
	for enemy: Dictionary in game.state.enemies:
		var anchor: Vector3 = game.art.at(enemy.pos, 0.8)
		var pixel: Vector2 = game.camera.unproject_position(anchor)
		if not area.has_point(pixel) or not game.camera.is_position_in_frustum(anchor):
			continue
		var separate := true
		for center in centers:
			if pixel.distance_to(center) < view.y * 0.074:
				separate = false
				break
		if separate:
			centers.append(pixel)
			clear.append(enemy)
	return clear

func on_effect(origin: Vector2, target: Vector2, kind: String) -> void:
	if kind == "arrow":
		last_shot = Engine.get_physics_frames()
		shot_count += 1
		arrow_flight = clampf(game.art.at(origin, 3.02).distance_to(game.art.at(target, 0.88)) / 30.0, 0.075, 0.24)

func photo(stem: String) -> void:
	await RenderingServer.frame_post_draw
	save_frame(stem)

func save_frame(stem: String) -> void:
	var calls := draws()
	var img := root.get_texture().get_image()
	check(img.get_size() == root.size and img.save_png(folder.path_join(stem + ".png")) == OK, "save " + stem)
	check(calls > 0 and calls <= BUDGET, "%s: %d draw calls" % [stem, calls])
	photos[stem] = {"draw_calls_last_frame": calls, "hero_xz": [game.state.hero.x, game.state.hero.y],
		"visible_enemy_species": visible_species(), "live_enemies": game.state.enemies.size(),
		"phase": STATE.Phase.keys()[game.state.phase]}

func border_survey() -> void:
	game.state.phase = STATE.Phase.DAY
	game.state.remaining = 50
	game.dark = 0.0
	var terrain: MeshInstance3D = game.art.find_child("RiverBasin", true, false)
	if terrain == null:
		check(false, "terrain in live scene")
		return
	var bounds := terrain.global_transform * terrain.get_aabb()
	# Project the four screen corners onto ground for all four map corners
	# and all presets. Even the farthest corner must still have terrain.
	var checked := 0
	for x in [-25.8, 25.8]:
		for z in [-25.8, 25.8]:
			game.state.hero = Vector2(x, z)
			game.reset_player_view()
			for preset in range(3):
				game.camera.set_preset(preset)
				var view: Vector2 = game.get_viewport().get_visible_rect().size
				for uv in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
					var ground: Vector2 = game.ground_at_screen(view * uv)
					check(ground.x > bounds.position.x and ground.x < bounds.end.x and ground.y > bounds.position.z and ground.y < bounds.end.z,
						"terrain perimeter at %s, camera %d" % [game.state.hero, preset])
					checked += 1
	game.state.hero = Vector2(23.4, -23.4)
	game.camera.set_preset(1)
	game.reset_player_view()
	Input.action_press("north")
	Input.action_press("east")
	for tick in range(50):
		await physics_frame
	Input.action_release("north")
	Input.action_release("east")
	check(game.state.hero.x >= 25.8 and game.state.hero.y <= -25.8, "walked up against the north-east boundary")
	game.camera.set_preset(2)
	await wait_draws(30)
	await photo("border_check")
	photos.border_check.corner_rays_checked = checked

func crowded_wave() -> Dictionary:
	# A separate high-density fixture puts the entire seventh wave in sight at
	# once. It uses normal actor models, towers, targeting and hit feedback.
	var sim := STATE.new(SEED)
	sim.day = 7
	sim.begin_day()
	sim.start_build()
	sim.wood = 120
	sim.stone = 100
	for slot in [[1, 2, -2], [2, -1, -4], [1, 2, 2], [4, 0, -2], [3, -4, 1], [1, -2, 3], [5, 3, 0], [5, -3, 0]]:
		check(sim.place(slot[0], Vector2i(slot[1], slot[2])), "place stress fixture building %s" % [slot])
	sim.hero = Vector2(0.3, -3.6)
	sim.start_night()
	for i in sim.wave_count():
		sim.spawn()
		var enemy: Dictionary = sim.enemies.back()
		enemy.pos = Vector2((i % 10 - 4.5) * 1.66, -7.4 - floori(i / 10.0) * 1.57)
		enemy.facing = enemy.pos.direction_to(sim.hero)
	game = OUTPOST.instantiate()
	game.state = sim
	game.menu = false
	game.dark = 1.0
	root.add_child(game)
	sim.finished.disconnect(game.record_outcome)
	var peak := 0
	var count: int = game.enemy_nodes.size()
	var on_screen := 0
	for enemy: Dictionary in sim.enemies:
		if game.camera.is_position_in_frustum(game.art.at(enemy.pos, 1.0)):
			on_screen += 1
	var end_tick := Engine.get_physics_frames() + 210
	var samples := 0
	while Engine.get_physics_frames() < end_tick:
		await RenderingServer.frame_post_draw
		peak = maxi(peak, draws())
		samples += 1
	check(count == sim.wave_count() and on_screen == count and sim.wave().boss, "entire final wave in view")
	check(peak > 0 and peak <= BUDGET, "crowded wave peak: %d" % peak)
	return {"starting_enemies": count, "initially_in_view": on_screen, "buildings": sim.buildings.size(),
		"sample_frames": samples, "peak_draw_calls": peak}

func remove_game() -> void:
	game.queue_free()
	await process_frame
	await process_frame
