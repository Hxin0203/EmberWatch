extends RefCounted

signal changed
signal notice(message: String)
signal effect(origin: Vector2, target: Vector2, kind: String)
signal enemy_hit(id: int, point: Vector2, damage: float)
signal finished(won: bool)

enum Phase { DAY, DUSK, BLESSING, BUILD, NIGHT, WON, LOST }

const CAMP := 10.8
const CELL := 2.0
const LANES := [Vector2(0, -24), Vector2(24, 0), Vector2(-24, 0)]
const LANE_NAMES := ["北", "东", "西"]
const CONFIG = preload("res://balance.json")
const RELICS := [
	["骤雷箭簇", "箭塔伤害 +35%，守望者移动速度 +12%"],
	["余烬之血", "英雄斩击回复生命，炽焰塔伤害 +35%"],
	["石灯之约", "核心恢复 40 点耐久，所有工事耐久提高"],
	["逐雾之步", "冲刺冷却缩短，背包负重影响减半"],
	["拾荒印", "立即获得木材和烬石，次日额外获得补给"],
	["烬火长矛", "守望者伤害和攻击距离大幅提升"]
]

var phase: Phase = Phase.DAY
var day := 1
var remaining := 0.0
var hero := Vector2(0, 5)
var aim := Vector2.DOWN
var hero_hp := 100.0
var hearth_hp := 210.0
var wood := 7
var stone := 5
var pack := Vector3i.ZERO
var samples := 0
var threat := 0
var nest_cleared := false
var relics: Array[int] = []
var offers: Array[int] = []
var sites: Array[Dictionary] = []
var buildings: Dictionary[Vector2i, Dictionary] = {}
var enemies: Array[Dictionary] = []
var kills := 0
var dash := 0.0
var dash_active := 0.0
var dash_direction := Vector2.ZERO
var attack_cooldown := 0.0
var swing_pending := false
var swing_direction := Vector2.DOWN
var hit_stop_left := 0.0
var invulnerable := 0.0
var next_spawn := 0.0
var spawned := 0
var enemy_id := 0
var seed_value: int

func _init(run_seed: int = 1947) -> void:
	seed_value = run_seed
	install_building(1,Vector2i(-3,-2))
	begin_day()

func begin_day() -> void:
	phase = Phase.DAY
	remaining = float(CONFIG.data.day_seconds) - (15 if day == 7 else 0)
	hero = Vector2(0, 5)
	hero_hp = float(CONFIG.data.hero_health)
	pack = Vector3i.ZERO
	samples = 0
	threat = 0
	nest_cleared = false
	dash = 0
	dash_active = 0
	attack_cooldown = 0
	swing_pending = false
	hit_stop_left = 0
	invulnerable = 0
	sites = [
		site(Vector2(5, -12.5), "枯木堆", "wood", 4),
		site(Vector2(12.5, 4), "赤杉残骸", "wood", 4),
		site(Vector2(-15, 4), "烬石矿", "stone", 4),
		site(Vector2(16, -9), "雷晶矿", "thunder", 3),
		site(Vector2(-19, -8), "雾林巢穴", "nest", 1),
		site(Vector2(8, -20), "古灯祭坛", "altar", 1),
		site(Vector2(-17, 12), "废弃商队", "trade", 1),
		site(Vector2(4, 16), "迷雾藏箱", "cache", 1)
	]
	if day > 1:
		var variation := float((day - 1) % 3) - 1
		sites[0].pos += Vector2(-1.5, -1.8) * variation
		sites[3].pos += Vector2(1.0, 1.7) * variation
		sites[5].pos += Vector2(2.4, 1.2) * variation
		sites[7].pos += Vector2(-1.8, 0.9) * variation
		wood += 3 + relics.count(4)
		stone += 2 + relics.count(4)
		hearth_hp = minf(float(CONFIG.data.hearth_health), hearth_hp + 26)
	for cell in buildings:
		var building := buildings[cell]
		building.hp = building.max_hp
		building.cooldown = 0.0
	changed.emit()

func site(pos: Vector2, title: String, kind: String, amount: int) -> Dictionary:
	return {"pos": pos, "title": title, "kind": kind, "amount": amount}

func wave() -> Dictionary:
	return CONFIG.data.waves[day - 1]

func wave_count() -> int:
	return int(wave().count) + mini(threat, 3) - (3 if nest_cleared else 0)

func warning() -> String:
	var directions: PackedStringArray = []
	for lane: int in wave().lanes:
		directions.append(LANE_NAMES[lane])
	return " / ".join(directions)

func inside() -> bool:
	return hero.length() <= CAMP

func load_size() -> int:
	return pack.x + pack.y + pack.z

func nearby_site() -> Dictionary:
	for p: Dictionary in sites:
		if p.amount > 0 and hero.distance_squared_to(p.pos) <= 4.0:
			return p
	return {}

func interact() -> void:
	if phase != Phase.DAY and phase != Phase.DUSK:
		return
	if hero.length() < 5 and load_size() > 0:
		bank()
		return
	if phase == Phase.DUSK:
		return
	var p := nearby_site()
	if p.is_empty():
		return
	var free := int(CONFIG.data.carry_limit) - load_size()
	if free <= 0:
		notice.emit("背包已满，返回烬火核心交付")
		return
	var taken := mini(free, int(p.amount))
	match p.kind:
		"wood": pack.x += taken
		"stone": pack.y += taken
		"thunder":
			if free < taken + 1:
				notice.emit("雷晶矿需要多留一格装载样本")
				return
			pack += Vector3i(0, taken, 1)
			threat += 2
		"nest":
			nest_cleared = true
			hero_hp = maxf(1, hero_hp - 12)
			pack.z += 1
			notice.emit("巢穴已清理，今晚敌潮减弱")
		"altar":
			threat += 3
			hero_hp = maxf(1, hero_hp - 15)
			pack.z += mini(2, free)
			notice.emit("带走古灯样本，今晚将引来更多暗影")
		"trade":
			if wood < 2:
				notice.emit("商队需要 2 木材")
				return
			wood -= 2
			pack.y += mini(3, free)
		"cache":
			pack.z += 1
	p.amount -= taken
	effect.emit(hero, p.pos, "gather")
	changed.emit()

func bank() -> void:
	wood += pack.x
	stone += pack.y
	samples += pack.z
	notice.emit("物资入库　木 %d · 石 %d · 样本 %d" % [pack.x, pack.y, pack.z])
	pack = Vector3i.ZERO
	effect.emit(hero, Vector2.ZERO, "bank")
	changed.emit()

func advance() -> void:
	match phase:
		Phase.DAY, Phase.DUSK:
			if not inside():
				notice.emit("先撤回烬火营地")
				return
			close_day()
		Phase.BUILD: start_night()

func close_day() -> void:
	if inside():
		if load_size() > 0:
			bank()
	else:
		if load_size() > 0:
			notice.emit("灰雾吞没了未撤回的背包")
		pack = Vector3i.ZERO
		hero = Vector2(0, 5)
	if samples > 0:
		phase = Phase.BLESSING
		var random := RandomNumberGenerator.new()
		random.seed = seed_value + day * 109
		var candidates: Array[int] = [0, 1, 2, 3, 4, 5]
		offers.clear()
		if threat > 0:
			var directed := 5 if samples >= 2 else 0
			offers.append(directed)
			candidates.erase(directed)
		while offers.size() < 3:
			offers.append(candidates.pop_at(random.randi_range(0, candidates.size() - 1)))
	else:
		start_build()
	changed.emit()

func bless(index: int) -> void:
	if phase != Phase.BLESSING or index < 0 or index >= offers.size():
		return
	var relic := offers[index]
	relics.append(relic)
	if relic == 2:
		hearth_hp = minf(float(CONFIG.data.hearth_health), hearth_hp + 40)
		for b: Dictionary in buildings.values():
			b.max_hp += 20
			b.hp += 20
	if relic == 4:
		wood += 4
		stone += 3
	samples = 0
	notice.emit("赐福 · " + RELICS[relic][0])
	start_build()

func start_build() -> void:
	phase = Phase.BUILD
	remaining = float(CONFIG.data.prep_seconds)
	changed.emit()

func start_night() -> void:
	phase = Phase.NIGHT
	spawned = 0
	next_spawn = 0.75
	remaining = 0
	changed.emit()

func can_build() -> bool:
	return phase == Phase.DAY or phase == Phase.BUILD

func cell_at(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).round())

func center(cell: Vector2i, span: int = 1) -> Vector2:
	return Vector2(cell) * CELL + Vector2.ONE * ((span - 1) * CELL / 2)

func occupying(cell: Vector2i) -> Dictionary:
	for anchor in buildings:
		var b := buildings[anchor]
		var rect := Rect2i(anchor, Vector2i.ONE * int(b.span))
		if rect.has_point(cell):
			return b
	return {}

func building_error(kind: int, cell: Vector2i) -> String:
	if not can_build() or kind not in range(CONFIG.data.buildings.size()):
		return "此时无法营造"
	var spec: Dictionary = CONFIG.data.buildings[kind]
	for x in range(int(spec.span)):
		for z in range(int(spec.span)):
			var target := cell + Vector2i(x, z)
			var point := center(target)
			if point.length() > CAMP - 0.65:
				return "营地之外"
			if absi(target.x) <= 1 and absi(target.y) <= 1:
				return "烬火核心占地"
			if absf(point.x - river(point.y)) < 2.1:
				return "河岸不可营造"
			if not occupying(target).is_empty():
				return "已有建筑"
			if Rect2(point - Vector2.ONE * 1.32, Vector2.ONE * 2.64).has_point(hero):
				return "守望者占据此格"
	if wood < spec.wood or stone < spec.stone:
		return "库存不足"
	return ""

func place(kind: int, cell: Vector2i) -> bool:
	var error := building_error(kind, cell)
	if not error.is_empty():
		notice.emit(error)
		return false
	var spec: Dictionary = CONFIG.data.buildings[kind]
	wood -= int(spec.wood)
	stone -= int(spec.stone)
	var b := install_building(kind,cell)
	effect.emit(b.pos, b.pos, "build")
	changed.emit()
	return true

func install_building(kind: int, cell: Vector2i) -> Dictionary:
	var spec: Dictionary = CONFIG.data.buildings[kind]
	var max_hp := float(spec.hp) + relics.count(2) * 20.0
	var b := {"cell": cell, "kind": kind, "span": int(spec.span), "hp": max_hp, "max_hp": max_hp,
		"level": 1, "cooldown": 0.0, "pos": center(cell, int(spec.span))}
	buildings[cell] = b
	return b

func upgrade(cell: Vector2i) -> void:
	var b := occupying(cell)
	if not can_build() or b.is_empty() or b.level >= 2:
		return
	if wood < 3 or stone < 2:
		notice.emit("升级需要 3 木材、2 烬石")
		return
	wood -= 3
	stone -= 2
	b.level = 2
	b.max_hp += 35
	b.hp = b.max_hp
	effect.emit(b.pos, b.pos, "build")
	changed.emit()

func remove(cell: Vector2i) -> void:
	var b := occupying(cell)
	if not can_build() or b.is_empty():
		return
	if hero.distance_to(b.pos) < 1.5:
		return
	wood += floori(float(CONFIG.data.buildings[b.kind].wood) / 2.0)
	stone += floori(float(CONFIG.data.buildings[b.kind].stone) / 2.0)
	buildings.erase(b.cell)
	changed.emit()

func river(z: float) -> float:
	return -12.7 + sin(z * 0.16) * 0.85

func ground_height(point: Vector2) -> float:
	if absf(point.y) > 1.55:
		return 0.01
	return lerpf(0.17, 0.01, smoothstep(2.48, 2.98, absf(point.x - river(0))))

func blocked(at: Vector2) -> bool:
	if absf(at.x) > 26 or absf(at.y) > 26:
		return true
	if at.length() < 1.75:
		return true
	if absf(at.x - river(at.y)) < 1.35 and absf(at.y) > 1.55:
		return true
	for x in [-0.28, 0.28]:
		for z in [-0.28, 0.28]:
			var b := occupying(cell_at(at + Vector2(x, z)))
			if not b.is_empty() and b.kind != 5 and b.hp > 0:
				return true
	return false

func sprint(direction: Vector2) -> void:
	if dash > 0 or phase in [Phase.BLESSING, Phase.WON, Phase.LOST]:
		return
	dash_direction = direction.normalized() if direction.length_squared() > 0 else aim
	dash_active = 0.16
	invulnerable = maxf(invulnerable, 0.24)
	dash = maxf(0.6, 1.7 - relics.count(3) * 0.38)
	effect.emit(hero, hero + dash_direction * 2, "dash")

func strike() -> void:
	if phase != Phase.NIGHT or attack_cooldown > 0:
		return
	attack_cooldown = 0.36
	swing_pending = true
	swing_direction = aim

func resolve_swing() -> void:
	swing_pending = false
	var reach := 2.6 + relics.count(5) * 0.45
	var damage := 29.0 + relics.count(5) * 13.0
	effect.emit(hero, hero + swing_direction * reach, "strike")
	for e: Dictionary in enemies:
		var offset: Vector2 = e.pos - hero
		if e.hp > 0 and offset.length() <= reach and (offset.length() < 0.9 or swing_direction.dot(offset.normalized()) >= -0.12):
			hit_enemy(e, damage, hero, 3.9)
			e.stun = 0.28
			hero_hp = minf(float(CONFIG.data.hero_health), hero_hp + relics.count(1) * 2)
			hit_stop_left = 0.04

func hit_enemy(enemy: Dictionary, damage: float, source: Vector2, force: float) -> void:
	if enemy.hp <= 0:
		return
	enemy.hp -= damage
	var resistance := 0.25 if enemy.kind == "boss" else (0.60 if enemy.kind == "brute" else 1.0)
	enemy["recoil"] = source.direction_to(enemy.pos) * force * resistance
	enemy_hit.emit(enemy.get("id", -1), enemy.pos, damage)

func tick(dt: float, movement: Vector2) -> void:
	if phase in [Phase.BLESSING, Phase.WON, Phase.LOST]:
		return
	if hit_stop_left > 0:
		hit_stop_left = maxf(0, hit_stop_left - dt)
		return
	dash = maxf(0, dash - dt)
	attack_cooldown = maxf(0, attack_cooldown - dt)
	if swing_pending and attack_cooldown <= 0.309:
		if phase == Phase.NIGHT:
			resolve_swing()
		else:
			swing_pending = false
	invulnerable = maxf(0, invulnerable - dt)
	var speed := 7.4 * (1.0 + relics.count(0) * 0.12)
	speed *= 1 - load_size() * (0.009 if 3 in relics else 0.018)
	if not movement.is_zero_approx():
		aim = movement.normalized()
	if dash_active > 0:
		dash_active -= dt
		speed += 13.5
		movement = dash_direction
	var step := movement * speed * dt
	if not blocked(hero + Vector2(step.x, 0)):
		hero.x += step.x
	if not blocked(hero + Vector2(0, step.y)):
		hero.y += step.y
	match phase:
		Phase.DAY:
			remaining -= dt
			if remaining <= 0:
				phase = Phase.DUSK
				remaining = float(CONFIG.data.dusk_seconds)
				notice.emit("灰雾回潮，立即撤回营地")
		Phase.DUSK:
			remaining -= dt
			if not inside():
				hero_hp = maxf(1, hero_hp - dt * 4)
			if remaining <= 0:
				close_day()
		Phase.BUILD:
			remaining -= dt
			if remaining <= 0:
				start_night()
		Phase.NIGHT: night_tick(dt)

func spawn() -> void:
	var spec := wave()
	var lanes: Array = spec.lanes
	var lane: int = lanes[spawned % lanes.size()]
	var pos: Vector2 = LANES[lane]
	if lane == 2:
		pos.y = 0.0
	else:
		pos += Vector2(-pos.y, pos.x).normalized() * (float(spawned % 5) - 2) * 0.76
	var boss := bool(spec.get("boss", false)) and spawned == wave_count() - 1
	var species := "shade"
	if boss:
		species = "boss"
	elif day >= 2 and spawned % 5 == 3:
		species = "brute"
	elif spawned % 6 == 4:
		species = "lancer"
	elif spawned % 4 == 2:
		species = "runner"
	var hp: float = float({"boss": 285.0, "brute": 82.0, "runner": 35.0, "lancer": 40.0, "shade": 48.0}[species]) * spec.hp
	enemies.append({"id": enemy_id, "pos": pos, "hp": hp, "max_hp": hp, "kind": species,
		"stun": 0.0, "burn": 0.0, "cooldown": 0.0, "recoil": Vector2.ZERO,
		"fuse": 0.0, "facing": pos.direction_to(Vector2.ZERO)})
	enemy_id += 1
	spawned += 1
	effect.emit(pos, pos, "spawn")

func night_tick(dt: float) -> void:
	next_spawn -= dt
	if spawned < wave_count() and next_spawn <= 0:
		spawn()
		next_spawn = maxf(0.65, float(CONFIG.data.spawn_gap) - (day - 1) * 0.08)
	for b: Dictionary in buildings.values():
		if b.hp <= 0:
			continue
		b.cooldown = maxf(0, b.cooldown - dt)
		if b.cooldown <= 0 and b.kind not in [0, 4]:
			fire(b)
	for e: Dictionary in enemies:
		if e.burn > 0:
			e.burn -= dt
			e.hp -= dt * 7
		if e.hp > 0:
			move_enemy(e, dt)
		if e.hp <= 0:
			kills += 1
			if kills % 4 == 0:
				stone += 1
			effect.emit(e.pos, e.pos, "death")
	enemies = enemies.filter(func(enemy: Dictionary) -> bool: return enemy.hp > 0)
	if hearth_hp <= 0 or hero_hp <= 0:
		phase = Phase.LOST
		finished.emit(false)
	elif spawned >= wave_count() and enemies.is_empty():
		if day == CONFIG.data.waves.size():
			phase = Phase.WON
			finished.emit(true)
		else:
			day += 1
			begin_day()
			notice.emit("第 %d 日　工事已修复，新的道路暴露在晨光下" % day)

func building_radius(kind: int, level: int = 1) -> float:
	var radius := float(CONFIG.data.buildings[kind].range)
	return radius + 1.0 if radius > 0.0 and level > 1 else radius

func fire(b: Dictionary) -> void:
	var spec: Dictionary = CONFIG.data.buildings[b.kind]
	var limit := building_radius(b.kind, b.level)
	var enemy: Dictionary = {}
	for target: Dictionary in enemies:
		var dist: float = b.pos.distance_to(target.pos)
		if target.hp > 0 and dist <= limit:
			enemy = target
			limit = dist
	if enemy.is_empty():
		return
	var speed := 1.0
	for other: Dictionary in buildings.values():
		if other.kind == 4 and other.hp > 0 and b.pos.distance_to(other.pos) < building_radius(other.kind, other.level):
			speed = maxf(speed, 1.25 + 0.12 * other.level)
	b.cooldown = float(spec.rate) / speed
	var damage := float(spec.damage) * (1.45 if b.level > 1 else 1.0)
	if b.kind == 1:
		damage *= 1 + relics.count(0) * 0.35
	if b.kind == 2:
		damage *= 1 + relics.count(1) * 0.35
	if enemy.kind == "brute" and b.kind != 1:
		damage *= 0.65
	hit_enemy(enemy, damage, b.pos, 2.4)
	if b.kind in [2, 5]:
		for nearby: Dictionary in enemies:
			if nearby != enemy and nearby.pos.distance_to(enemy.pos) < 2.45:
				hit_enemy(nearby, damage * 0.65, enemy.pos, 2.8)
			if nearby.pos.distance_to(enemy.pos) < 2.45:
				nearby.burn = 2.4 if b.kind == 2 else nearby.burn
				nearby.stun = 0.7 if b.kind == 5 else nearby.stun
	if b.kind == 3:
		enemy.stun = 0.45
	effect.emit(b.pos, enemy.pos, ["wall", "arrow", "ember", "guard", "chime", "trap"][b.kind])

func move_enemy(e: Dictionary, dt: float) -> void:
	e.stun = maxf(0, e.stun - dt)
	e.cooldown = maxf(0, e.cooldown - dt)
	var recoil: Vector2 = e.get("recoil", Vector2.ZERO)
	if recoil.length_squared() > 0.006:
		var pushed: Vector2 = e.pos + recoil * dt
		if not blocked(pushed):
			e.pos = pushed
		e.recoil = recoil * exp(-12.0 * dt)
	if e.get("fuse", 0.0) > 0:
		e.fuse -= dt
		if e.fuse <= 0:
			detonate(e)
		return
	# The muzzle of a quadruped projects well in front of its body pivot.
	var reach: float = {"boss": 2.25, "brute": 1.57, "shade": 1.50, "runner": 0.75, "lancer": 4.6}[e.kind]
	var damage := 21.0 if e.kind == "boss" else (11.0 if e.kind == "brute" else 7.0)
	var to_hero: float = e.pos.distance_to(hero)
	var chase := to_hero < 3.0 and hero.length() < CAMP + 3
	if e.stun > 0:
		return
	var target := hero if chase else Vector2.ZERO
	var direction: Vector2 = e.pos.direction_to(target)
	# Keep western enemies on the bridge approach while they are across the river.
	if e.pos.x < river(e.pos.y) + 1.5 and absf(e.pos.y) > 1.0:
		direction = e.pos.direction_to(Vector2(river(0) + 2.0, 0))
	e.facing = direction
	var speed: float = {"boss": 2.1, "brute": 2.7, "runner": 5.5, "lancer": 3.45, "shade": 3.8}[e.kind]
	var front: Vector2 = e.pos + direction * (0.6 + reach * 0.5)
	var building := occupying(cell_at(front))
	if not building.is_empty() and building.kind != 5 and building.hp > 0:
		if e.kind == "runner":
			e.fuse = 0.67
			return
		if e.cooldown <= 0:
			e.cooldown = 1.24 if e.kind == "lancer" else 0.8
			building.hp -= damage
			effect.emit(e.pos, building.pos, "spear" if e.kind == "lancer" else "enemy")
		return
	if (chase and to_hero <= reach) or (not chase and e.pos.length() < 2.05 + reach):
		if e.cooldown <= 0:
			if e.kind == "runner":
				e.fuse = 0.67
				return
			e.cooldown = 1.24 if e.kind == "lancer" else 0.75
			if chase and invulnerable <= 0:
				hero_hp -= damage
				invulnerable = 0.38
				effect.emit(e.pos, hero, "spear" if e.kind == "lancer" else "enemy")
			elif not chase:
				hearth_hp -= damage
				effect.emit(e.pos, Vector2.ZERO, "spear" if e.kind == "lancer" else "enemy")
		return
	var side := direction.orthogonal()
	var steer := 0.0
	for other: Dictionary in enemies:
		if other.id == e.id or other.hp <= 0:
			continue
		var apart: Vector2 = e.pos - other.pos
		var space := 2.0 if e.kind == "boss" or other.kind == "boss" else 1.5
		if apart.length_squared() >= space * space:
			continue
		var lateral := apart.dot(side)
		var sign_side := signf(lateral) if absf(lateral) > 0.06 else (1.0 if e.id > other.id else -1.0)
		steer += sign_side * (1.0 - apart.length() / space)
	var step := (direction + side * clampf(steer, -1.0, 1.0)).normalized() * speed * dt
	var next: Vector2 = e.pos + step
	if absf(next.x - river(next.y)) < 1.6:
		next.y = clampf(next.y, -1.15, 1.15)
	e.pos = next

func detonate(e: Dictionary) -> void:
	var point: Vector2 = e.pos
	if point.distance_to(hero) <= 2.85 and invulnerable <= 0:
		hero_hp -= 12.0
		invulnerable = 0.38
	if point.length() <= 4.0:
		hearth_hp -= 12.0
	for b: Dictionary in buildings.values():
		var span: int = CONFIG.data.buildings[b.kind].span
		var half_width := CELL * span * 0.5
		var edge := ((point - Vector2(b.pos)).abs() - Vector2.ONE * half_width).max(Vector2.ZERO)
		if b.hp > 0 and edge.length() <= 2.4:
			b.hp -= 12.0
	e.hp = 0.0
	effect.emit(point, point, "blast")
