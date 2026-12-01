extends SceneTree

const STATE = preload("res://run_state.gd")

var failures := 0

func _initialize() -> void:
	check_routes()
	check_economy()
	check_buildings()
	check_coverage()
	check_melee_and_specialists()
	check_first_night()
	check_chapter()
	check_complete_run()
	print("Emberwatch gameplay assertions: %d failure(s)." % failures)
	quit(1 if failures else 0)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("CHECK: " + message)

func check_routes() -> void:
	var sim := STATE.new()
	check(not sim.blocked(Vector2(sim.river(0),0)), "bridge is navigable")
	check(sim.blocked(Vector2(sim.river(4),4)), "water blocks travel")
	check(sim.blocked(Vector2.ZERO), "hero cannot walk through hearth")
	check(sim.blocked(Vector2(27, 0)), "hero stays inside world")

func check_economy() -> void:
	var sim := STATE.new()
	sim.hero = Vector2(16,-9)
	sim.interact()
	check(sim.pack == Vector3i(0,3,1), "thunder mine feeds cargo and directional sample")
	check(sim.threat == 2 and sim.wave_count() == 11, "expedition changes the night wave")
	sim.hero = Vector2(0,4)
	sim.interact()
	check(sim.stone == 8 and sim.samples == 1 and sim.pack == Vector3i.ZERO, "camp banking commits cargo")
	sim.advance()
	check(sim.phase == STATE.Phase.BLESSING and sim.offers.size() == 3 and sim.offers[0] == 0, "sample yields three directed offers")
	sim.bless(0)
	check(sim.relics == [0] and sim.phase == STATE.Phase.BUILD, "chosen blessing persists")
	var late := STATE.new()
	late.hero = Vector2(12.5,4)
	late.interact()
	late.tick(71,Vector2.ZERO)
	check(late.phase == STATE.Phase.DUSK and late.pack.x > 0, "dusk begins before cargo loss")
	late.tick(15,Vector2.ZERO)
	check(late.phase == STATE.Phase.BUILD and late.pack == Vector3i.ZERO and late.wood == 7, "late player loses only loose cargo")

func check_buildings() -> void:
	var sim := STATE.new()
	check(not sim.place(1,Vector2i(0,0)), "tower cannot overlap core")
	check(not sim.place(1,Vector2i(5,0)), "entire tower footprint must fit")
	check(sim.place(1,Vector2i(2,-2)), "valid tower places")
	check(sim.occupying(Vector2i(3,-1)).kind == 1, "2x2 footprint reserved")
	check(not sim.place(0,Vector2i(3,-1)), "overlap blocked")
	check(sim.blocked(Vector2(6,-2)), "construction blocks hero")
	check(sim.wood == 3 and sim.stone == 3, "cost taken once")
	sim.upgrade(Vector2i(3,-1))
	check(sim.occupying(Vector2i(2,-2)).level == 2 and sim.wood == 0, "upgrade resolves occupied cell")
	sim.remove(Vector2i(3,-1))
	check(sim.occupying(Vector2i(3,-1)).is_empty() and sim.wood == 2, "demolition clears footprint and refunds")

func check_coverage() -> void:
	var sim := STATE.new()
	var tower := sim.occupying(Vector2i(-3, -2))
	var beacon := sim.install_building(4, Vector2i(2, 2))
	var enemy := {"kind": "shade", "hp": 500.0, "pos": Vector2.ZERO}
	sim.enemies.append(enemy)
	check(sim.building_radius(0, 2) == 0.0, "walls have no range at either level")
	for level in [1, 2]:
		tower.level = level
		beacon.level = level
		var attack_range := sim.building_radius(tower.kind, level)
		var aura_range := sim.building_radius(beacon.kind, level)
		check(attack_range == 9.0 + level and aura_range == 8.0 + level, "original tower and beacon ranges")
		beacon.pos = tower.pos + Vector2.UP * aura_range
		enemy.pos = tower.pos + Vector2.RIGHT * (attack_range + 0.01)
		enemy.hp = 500.0
		sim.fire(tower)
		check(enemy.hp == 500.0, "target outside the ring takes no damage")
		enemy.pos = tower.pos + Vector2.RIGHT * attack_range
		sim.fire(tower)
		var base_rate: float = STATE.CONFIG.data.buildings[tower.kind].rate
		check(enemy.hp < 500.0 and is_equal_approx(tower.cooldown, base_rate), "attack includes its edge, beacon excludes its edge")
		beacon.pos += Vector2.DOWN * 0.02
		sim.fire(tower)
		check(tower.cooldown < base_rate, "tower inside the beacon ring gains its bonus")

func check_melee_and_specialists() -> void:
	var sim := STATE.new()
	sim.buildings.clear()
	sim.start_night()
	sim.next_spawn = 10.0
	sim.hero = Vector2(4, 4)
	sim.aim = Vector2.UP
	sim.spawn()
	var shade := sim.enemies.back() as Dictionary
	shade.pos = sim.hero + sim.aim * 1.8
	var impacts: Array[float] = []
	sim.enemy_hit.connect(func(_id: int, _point: Vector2, damage: float) -> void: impacts.append(damage))
	sim.strike()
	sim.strike()
	for i in 4:
		sim.tick(1.0 / 60, Vector2.ZERO)
	check(impacts == [29.0] and shade.hp == shade.max_hp - 29.0, "one melee swing hits once after its windup")
	check(sim.hit_stop_left > 0 and shade.recoil.dot(sim.aim) > 0, "melee starts hit stop and pushes the target away")
	var contact: Vector2 = shade.pos
	sim.tick(1.0 / 60, Vector2.RIGHT)
	check(shade.pos == contact and sim.hero == Vector2(4, 4), "positions hold during hit stop")
	for i in 5:
		sim.tick(1.0 / 60, Vector2.ZERO)
	check(shade.pos.distance_to(sim.hero) > contact.distance_to(sim.hero), "recoil resumes after hit stop")

	sim.enemies.clear()
	sim.spawned = 2
	sim.spawn()
	var runner := sim.enemies.back() as Dictionary
	runner.pos = sim.hero + Vector2.RIGHT * 0.55
	sim.tick(1.0 / 60, Vector2.ZERO)
	check(runner.kind == "runner" and runner.fuse > 0 and sim.hero_hp == 100, "sac signals its fuse before dealing damage")
	for i in 43:
		sim.tick(1.0 / 60, Vector2.ZERO)
	check(sim.enemies.is_empty() and sim.kills == 1 and sim.hero_hp == 88, "sac explodes once within reach")

	sim.spawned = 4
	sim.spawn()
	var lancer := sim.enemies.back() as Dictionary
	lancer.pos = Vector2(0, -6.2)
	var health := sim.hearth_hp
	sim.tick(1.0 / 60, Vector2.ZERO)
	check(lancer.kind == "lancer" and lancer.pos == Vector2(0, -6.2) and sim.hearth_hp < health,
		"lancer strikes from outside melee reach")

func check_first_night() -> void:
	var sim := STATE.new()
	var arrows: Array[String] = []
	sim.effect.connect(func(_origin: Vector2,_target: Vector2,kind: String) -> void:
		if kind == "arrow":
			arrows.append(kind)
	)
	sim.place(1,Vector2i(2,-3))
	sim.place(0,Vector2i(0,-3))
	sim.advance()
	sim.advance()
	var wall := sim.occupying(Vector2i(0,-3))
	for frame in range(60 * 65):
		var nearest: Dictionary = {}
		var range_to_hero := INF
		for e: Dictionary in sim.enemies:
			var distance: float = sim.hero.distance_to(e.pos)
			if distance < range_to_hero:
				nearest = e
				range_to_hero = distance
		var move := Vector2.ZERO
		if not nearest.is_empty():
			sim.aim = sim.hero.direction_to(nearest.pos)
			move = sim.aim if range_to_hero > 2.0 else Vector2.ZERO
			if range_to_hero < 2.6:
				sim.strike()
		sim.tick(1.0/60.0,move)
		if sim.phase != STATE.Phase.NIGHT:
			break
	check(arrows.size() > 0, "built arrow tower fires in a real wave")
	check(sim.day == 2 and sim.phase == STATE.Phase.DAY, "active first-night defense advances to day two")
	check(wall.hp == wall.max_hp, "dawn repairs walls")

func check_chapter() -> void:
	var sim := STATE.new()
	check(STATE.CONFIG.data.waves.size() == 7, "seven nights are configured")
	for boss_day in [4,7]:
		sim.day = boss_day
		sim.start_night()
		sim.spawned = sim.wave_count() - 1
		sim.spawn()
		check(sim.enemies.back().kind == "boss", "boss scheduled on night %d" % boss_day)
		sim.enemies.clear()
	sim.spawned = sim.wave_count()
	sim.night_tick(1.0/60.0)
	check(sim.phase == STATE.Phase.WON, "clearing night seven wins")
	sim.start_night()
	sim.hearth_hp = -1
	sim.night_tick(1.0/60.0)
	check(sim.phase == STATE.Phase.LOST, "destroying hearth loses")

func check_complete_run() -> void:
	var sim := STATE.new(108)
	var boss_deaths := 0
	for day in range(1,8):
		for site: Dictionary in sim.sites:
			if site.kind not in ["wood","stone","cache","nest"]:
				continue
			sim.hero = site.pos
			sim.interact()
			sim.hero = Vector2(0,4)
			sim.interact()
		sim.advance()
		if sim.phase == STATE.Phase.BLESSING:
			var index := sim.offers.find(0)
			sim.bless(index if index >= 0 else 0)
		var plan := [
			[1, Vector2i(2,-3)], [2, Vector2i(-1,-4)], [1, Vector2i(2,2)],
			[4, Vector2i(0,-2)], [2, Vector2i(-4,1)], [1, Vector2i(-2,3)],
			[1, Vector2i(3,-1)], [5, Vector2i(-3,0)], [5, Vector2i(2,1)]
		]
		for task: Array in plan:
			var existing := sim.occupying(task[1])
			if sim.building_error(task[0],task[1]).is_empty():
				sim.place(task[0],task[1])
			elif not existing.is_empty() and existing.cell == task[1] and existing.level < 2:
				sim.upgrade(task[1])
		sim.advance()
		var boss_seen := false
		for frame in range(60 * 100):
			var nearest: Dictionary = {}
			var range_to_hero := INF
			var move := Vector2.ZERO
			for e: Dictionary in sim.enemies:
				boss_seen = boss_seen or e.kind == "boss"
				var distance: float = sim.hero.distance_to(e.pos)
				if distance < range_to_hero:
					nearest = e
					range_to_hero = distance
			if not nearest.is_empty():
				sim.aim = sim.hero.direction_to(nearest.pos)
				if range_to_hero < 2.5:
					sim.strike()
			sim.tick(1.0/60.0,move)
			if sim.phase != STATE.Phase.NIGHT:
				break
		if sim.phase not in [STATE.Phase.DAY,STATE.Phase.WON]:
			check(false,"chapter strategy stalled on day %d with %d core health" % [day,sim.hearth_hp])
			return
		if boss_seen:
			boss_deaths += 1
	check(sim.phase == STATE.Phase.WON and boss_deaths == 2,"one complete chapter with both bosses")
	print("Chapter strategy completed with %d core health and %d kills." % [sim.hearth_hp,sim.kills])
