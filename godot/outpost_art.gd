extends Node3D

const GROUND = preload("res://ink_ground.gdshader")
const KEEPER = preload("res://assets/keeper.glb")
const TOWER = preload("res://assets/watchtower.glb")

var paint: Dictionary[String, StandardMaterial3D] = {}
var sky: Environment
var sun: DirectionalLight3D
var hearth: OmniLight3D
var flames: Array[MeshInstance3D] = []
var rng := RandomNumberGenerator.new()
var occlusion := preload("res://scenery_occlusion.gd").new()

func material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key := color.to_html() + str(glow)
	if paint.has(key):
		return paint[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	paint[key] = m
	return m

func solid(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = material(color, glow)
	model.position = pos
	parent.add_child(model)
	return model

func block(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return solid(parent, mesh, pos, color)

func taper(parent: Node3D, pos: Vector3, foot: float, top: float, height: float, sides: int, color: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = foot
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return solid(parent, mesh, pos, color, glow)

func beam(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var part := block(parent, (a + b) * 0.5, Vector3(width, width, a.distance_to(b)), color)
	part.look_at(parent.to_global(b), Vector3.UP if absf((b-a).normalized().y) < 0.98 else Vector3.FORWARD)

func at(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x, height, p.y)

func setup(state) -> void:
	rng.seed = 31811
	sky = Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#222c33")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.fog_enabled = true
	sky.fog_density = 0.0
	var settings := WorldEnvironment.new()
	settings.environment = sky
	add_child(settings)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -32, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 68
	add_child(sun)
	make_field(state)
	make_core()
	for point in [Vector2(-2.6, 5.8), Vector2(2.6, 5.8), Vector2(6.4, -3.9), Vector2(-6.4, -3.9)]:
		make_lamp(at(point), 1.65)
	scatter_forest(state)

func make_field(state) -> void:
	var triangles := SurfaceTool.new()
	triangles.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-32, 32):
		for x in range(-35, 35):
			for uv in [Vector2(x,z),Vector2(x+1,z),Vector2(x,z+1),Vector2(x+1,z),Vector2(x+1,z+1),Vector2(x,z+1)]:
				var distance := absf(uv.x - state.river(uv.y))
				var y := -0.48 * (1.0 - smoothstep(0.6, 2.4, distance))
				triangles.add_vertex(at(uv, y))
	triangles.generate_normals()
	var land := MeshInstance3D.new()
	land.mesh = triangles.commit()
	var surface := ShaderMaterial.new()
	surface.shader = GROUND
	land.material_override = surface
	add_child(land)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-33, 33):
		var left := float(state.river(z)) - 1.37
		var right := float(state.river(z+1)) - 1.37
		for v in [Vector3(left,-0.24,z), Vector3(left+2.74,-0.24,z), Vector3(right,-0.24,z+1),
			Vector3(left+2.74,-0.24,z), Vector3(right+2.74,-0.24,z+1), Vector3(right,-0.24,z+1)]:
			water.add_vertex(v)
	water.generate_normals()
	solid(self, water.commit(), Vector3.ZERO, Color("#587c7a"))
	for z in range(-28, 28):
		if abs(z) > 2:
			var rx: float = state.river(z)
			block(self, Vector3(rx+rng.randf_range(-0.85,0.85), -0.228, z + rng.randf()), Vector3(rng.randf_range(0.2,0.83),0.005,0.035), Color("#86aaa1"))
	for i in range(15):
		var x: float = state.river(0) - 2.8 + i * 0.40
		block(self, Vector3(x, 0.10, 0), Vector3(0.38, 0.17, 3.1), Color("#9c6942") if i % 3 else Color("#bc8855"))
		if i % 5 == 0 or i == 14:
			for side in [-1, 1]:
				block(self, Vector3(x, 0.45, side * 1.58), Vector3(0.17, 1.08, 0.17), Color("#5c4933"))
	for side in [-1, 1]:
		block(self, Vector3(state.river(0),0.72,side*1.58),Vector3(5.9,0.12,0.12),Color("#755338"))
	for i in range(35):
		var angle := TAU * i / 35.0
		var p := Vector2(cos(angle), sin(angle)) * 5.9
		taper(self, at(p, 0.055), 0.20, 0.21, 0.11, 5, Color("#8c7958"))

func make_core() -> void:
	var core := Node3D.new()
	add_child(core)
	for t in range(3):
		var stage := taper(core, Vector3(0, 0.13+t*0.21, 0), 2.0-t*0.22, 2.0-t*0.22, 0.27, 8, Color("#877969").lightened(t*0.09))
		stage.rotation.y = PI/8
	for i in range(8):
		var angle := i * TAU / 8.0
		var p := Vector3(cos(angle), 0, sin(angle)) * 1.37
		block(core, p+Vector3(0,0.49,0), Vector3(0.39,0.16,0.31), Color("#bd9d66")).rotation.y = -angle
		if i % 2 == 0:
			beam(core, p * 0.76 + Vector3.UP*0.53, p * 0.48 + Vector3.UP*1.85, 0.21, Color("#493b30"))
	taper(core, Vector3(0,1.54,0), 0.71,1.15,0.57, 10, Color("#664c38"))
	taper(core, Vector3(0,1.83,0), 1.19,1.16,0.15, 10, Color("#c28942"))
	taper(core, Vector3(0,1.92,0), 1.02,0.91,0.06, 10, Color("#ed732d"), 0.8)
	for i in range(7):
		var a := i*TAU/7.0
		flames.append(taper(core, Vector3(cos(a)*0.58,2.25,sin(a)*0.58), 0.35,0.02,0.9, 6, Color("#ffd480") if i%2 else Color("#f7842f"), 1.45))
	hearth = OmniLight3D.new()
	hearth.light_color = Color("#ffb35f")
	hearth.omni_range = 13
	hearth.position = Vector3(0, 3.1, 0)
	core.add_child(hearth)
	occlusion.track(core)

func make_lamp(pos: Vector3, height: float) -> void:
	block(self, pos+Vector3.UP*height*0.5, Vector3(0.12,height,0.12), Color("#484036"))
	taper(self, pos+Vector3.UP*height, 0.22,0.17,0.35, 6, Color("#ffc464"), 1.4)
	taper(self, pos+Vector3.UP*(height+0.23), 0.25,0.02,0.16, 6, Color("#755439"))

func scatter_forest(state) -> void:
	for z in range(-30, 31, 4):
		for x in range(-30, 31, 4):
			var p := Vector2(x+rng.randf_range(-1.4,1.4), z+rng.randf_range(-1.4,1.4))
			if p.length() < 11.9 or absf(p.y) < 2.4 or absf(p.x) < 2.4 or absf(p.x-state.river(p.y)) < 2.9:
				continue
			if state.sites.any(func(site: Dictionary) -> bool: return p.distance_to(site.pos) < 2.1):
				continue
			if p.y > 7 and absf(p.x) < 7 and p.y < 18:
				continue
			if rng.randf() < 0.77:
				tree(p, rng.randf_range(2.8, 5.2), rng.randi_range(0, 2))
			else:
				var rock := taper(self, at(p,0.18), rng.randf_range(0.35,0.7),0.28,0.45, 5, Color("#7c7968"))
				rock.rotation.y = rng.randf()*TAU
	for i in range(310):
		var p := Vector2(rng.randf_range(-25,25),rng.randf_range(-25,25))
		if absf(p.x-state.river(p.y)) < 2.15 or minf(absf(p.x), absf(p.y)) < 1.8 or p.length() < 5.3:
			continue
		for j in range(2):
			var blade := taper(self, at(p + Vector2(j*0.11,0), 0.13), 0.12,0.02,rng.randf_range(0.20,0.40),3,Color("#6e783d") if i%3 else Color("#b98b46"))
			blade.rotation.z = [-0.25,0.27][j]

func tree(p: Vector2, height: float, palette: int) -> void:
	var pine := Node3D.new()
	pine.name = "Pine"
	pine.position = at(p)
	add_child(pine, true)
	var bark := Color("#69513c")
	var foliage: Array[Color] = [Color("#2c5042"),Color("#56623e"),Color("#986035")]
	taper(pine, Vector3.UP * height * 0.36, 0.30,0.14,height*0.72, 7,bark)
	for i in range(4):
		var c := foliage[palette].lightened(i*0.056)
		var scale := height*(0.32-i*0.052)
		var crown := taper(pine, at(Vector2(i*0.08, -i*0.09),height*(0.48+i*0.14)),scale,scale*0.07,height*0.37, 8,c)
		crown.rotation.y = rng.randf() * TAU
	occlusion.track(pine)

func update_light(amount: float, clock: float) -> void:
	var night := clampf(amount,0,1)
	sun.light_color = Color("#ffe7bd").lerp(Color("#9caedb"), night)
	sun.light_energy = lerpf(0.93, 0.46, night)
	sun.rotation_degrees.x = lerpf(-55,-30,night)
	sky.ambient_light_color = Color("#e0dfc2").lerp(Color("#677bb0"), night)
	sky.ambient_light_energy = lerpf(0.59, 0.51, night)
	sky.fog_light_color = Color("#80928a").lerp(Color("#303e62"), night)
	sky.fog_density = lerpf(0.0017, 0.008, night)
	hearth.light_energy = 1.0 + 3.7*night + sin(clock*9.0)*0.33
	for i in range(flames.size()):
		flames[i].scale.y = 0.82 + sin(clock*7+i*1.21)*0.24
		flames[i].rotation.z = sin(clock*3+i)*0.13

func building(kind: int, scale_factor: float = 1.0) -> Node3D:
	var model := Node3D.new()
	var wood := Color("#855438")
	var copper := Color("#c48c48")
	var slate := Color("#7b8073")
	match kind:
		0:
			block(model, Vector3(0,0.25,0),Vector3(1.89,0.5,0.72),slate)
			for i in range(5):
				taper(model, Vector3(-0.72+i*0.36,0.99,0),0.193,0.136,1.32+0.08*(i%2),6,wood.lightened(float(i%3)*0.09))
				taper(model, Vector3(-0.72+i*0.36,1.75,0),0.14,0,0.26,6,copper.darkened(0.15))
			for y in [0.76,1.24]:
				block(model,Vector3(0,y,0.23),Vector3(1.95,0.12,0.14),wood.darkened(0.22))
		1: model.add_child(TOWER.instantiate())
		2:
			for j in range(3):
				taper(model,Vector3(0,0.33+j*0.48,0),1.34-j*0.17,1.26-j*0.17,0.59,8,slate.lightened(j*0.05))
			var barrel := taper(model,Vector3(0,2.0,-0.03),0.48,0.62,1.65,10,Color("#665653"))
			barrel.rotation.x = -0.89
			taper(model,Vector3(0,2.47,-0.55),0.48,0.42,0.20,10,Color("#fa9943"),1.7).rotation.x = -0.89
			for x in [-0.93,0.93]:
				block(model,Vector3(x,1.46,0),Vector3(0.17,0.58,0.7),copper)
		3:
			block(model,Vector3(0,0.16,0),Vector3(2.85,0.31,2.55),slate)
			block(model,Vector3(0,0.90,0),Vector3(2.62,1.53,2.25),Color("#a28b64"))
			for side in [-1,1]:
				var roof := block(model,Vector3(side*0.58,1.99,0),Vector3(1.62,0.15,2.72),Color("#375b65"))
				roof.rotation.z = -side*0.61
				for z in [-1.06,1.06]:
					block(model,Vector3(side*1.23,0.97,z),Vector3(0.20,1.8,0.19),wood)
			block(model,Vector3(0,0.73,1.15),Vector3(0.73,1.25,0.12),wood.darkened(0.27))
			block(model,Vector3(0.68,1.33,1.15),Vector3(0.30,0.33,0.1),copper)
		4:
			taper(model,Vector3(0,0.21,0),0.82,0.74,0.42,6,slate)
			var crystal := taper(model,Vector3(0,1.24,0),0.53,0.16,1.9,5,Color("#64aec0"),0.75)
			crystal.rotation.z = 0.20
			for side in [-1,1]:
				taper(model,Vector3(side*0.4,0.75,0.24),0.22,0.08,0.91,5,Color("#82bec3"),0.36)
		5:
			taper(model,Vector3(0,0.11,0),0.82,0.84,0.24,8,slate)
			taper(model,Vector3(0,0.24,0),0.61,0.61,0.04,8,Color("#9c4d36"))
			for i in range(8):
				var a := TAU*i/8.0
				taper(model,Vector3(cos(a)*0.57,0.32,sin(a)*0.57),0.055,0.055,0.14,4,Color("#ffb15d"),0.6)
	model.scale = Vector3.ONE * scale_factor
	return model
