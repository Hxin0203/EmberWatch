extends Node3D

const LANDSCAPE = preload("res://outpost_landscape.gd")
const FACETS = preload("res://world_mesh.gd")
const MIST = preload("res://assets/shaders/returning_mist.gdshader")
const TOWER = preload("res://assets/watchtower.glb")

var paint: Dictionary[String, StandardMaterial3D] = {}
var sky: Environment
var sun: DirectionalLight3D
var hearth: OmniLight3D
var mist_wall := MeshInstance3D.new()
var mist_material := ShaderMaterial.new()
var facet_material := FACETS.facet_material()
var building_meshes: Dictionary[int, ArrayMesh] = {}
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

func at(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x, height, p.y)


func setup(state) -> void:
	sky = Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.fog_enabled = true
	sky.fog_light_energy = 0.95
	var settings := WorldEnvironment.new()
	settings.environment = sky
	add_child(settings)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-34,0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48
	sun.shadow_bias = 0.035
	add_child(sun)
	LANDSCAPE.new().setup(self,state,occlusion)
	make_bridge(state.river(0))
	make_core()
	var lamps := Node3D.new()
	add_child(lamps)
	for point in [Vector2(-2.6,5.8),Vector2(2.6,5.8),Vector2(6.4,-3.9),Vector2(-6.4,-3.9)]:
		var pos := at(point)
		block(lamps,pos+Vector3.UP*0.76,Vector3(0.10,1.52,0.10),Color("#473d35"))
		taper(lamps,pos+Vector3.UP*1.54,0.12,0.16,0.25,5,Color("#ecac5d"),0.48)
		taper(lamps,pos+Vector3.UP*1.71,0.21,0.02,0.14,5,Color("#514744"))
	merge_decor(lamps)
	make_mist()
	update_light(0.0,0.0)

func add_baked(parent: Node3D, mesh: ArrayMesh) -> void:
	var geometry := MeshInstance3D.new()
	geometry.name = "Facets"
	geometry.mesh = mesh
	geometry.material_override = facet_material
	parent.add_child(geometry)

func merge_decor(group: Node3D) -> ArrayMesh:
	var b := FACETS.new()
	b.collect(group)
	var baked := b.finish()
	# Only delete the roots housing static geometry. Site markers and later
	# interaction components remain owned by the original scene.
	for child in group.get_children():
		if child is MeshInstance3D or (child is Node3D and not child.find_children("*","MeshInstance3D",true,false).is_empty()):
			child.free()
	add_baked(group,baked)
	return baked

func make_bridge(center: float) -> void:
	var bridge := Node3D.new()
	bridge.name = "TimberBridge"
	add_child(bridge)
	bridge.position.x = center
	for i in range(15):
		var x := -2.80 + i*0.40
		var timber := Color("#996b4a").lightened(float(i%3)*0.045)
		block(bridge,Vector3(x,0.09,0),Vector3(0.374,0.17,3.05-0.06*(i%3)),timber)
	for side in [-1,1]:
		for x in [-2.85,-0.84,0.84,2.85]:
			block(bridge,Vector3(x,0.05,side*1.5),Vector3(0.15,1.93,0.15),Color("#624b3c"))
			taper(bridge,Vector3(x,0.76,side*1.5),0.125,0.128,0.1,6,Color("#cfac72"))
		block(bridge,Vector3(0,0.70,side*1.5),Vector3(5.95,0.13,0.13),Color("#795e43"))
		block(bridge,Vector3(0,-0.13,side*1.0),Vector3(5.96,0.22,0.18),Color("#544539"))
	merge_decor(bridge)

func make_core() -> void:
	var core := Node3D.new()
	core.name = "EmberBrazier"
	add_child(core)
	for level in range(3):
		var radius := 1.93 - level*0.27
		taper(core,Vector3.UP*(0.085+level*0.165),radius,radius-0.035,0.18,8,Color("#817b72").lightened(level*0.042)).rotation.y = PI/8
	for i in range(8):
		var angle := TAU*i/8
		var dir := Vector3(cos(angle),0,sin(angle))
		var foot := dir*1.12+Vector3.UP*0.44
		var rim := dir*0.87+Vector3.UP*1.55
		var leg := block(core,(foot+rim)*0.5,Vector3(0.16,foot.distance_to(rim),0.16),Color("#535052"))
		leg.quaternion = Quaternion(Vector3.UP,(rim-foot).normalized())
		taper(core,dir*1.18+Vector3.UP*0.48,0.16,0.115,0.09,6,Color("#ba925f"))
	taper(core,Vector3.UP*1.43,0.51,1.07,0.53,10,Color("#67524d"))
	taper(core,Vector3.UP*1.68,1.11,1.13,0.16,10,Color("#af7943"))
	taper(core,Vector3.UP*1.78,0.98,0.91,0.075,10,Color("#dc6e35"),0.22)
	for i in range(5):
		var log_piece := block(core,Vector3(sin(i*1.8)*0.29,1.83,cos(i*1.8)*0.28),Vector3(0.18,0.16,1.12),Color("#6e4133"))
		log_piece.rotation.y = i*1.04
	merge_decor(core)
	core.add_child(fire_particles(false))
	core.add_child(fire_particles(true))
	hearth = OmniLight3D.new()
	hearth.light_color = Color("#ffab60")
	hearth.omni_range = 12.0
	hearth.position.y = 2.9
	core.add_child(hearth)
	occlusion.track(core)

func fire_particles(sparks: bool) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "RisingSparks" if sparks else "FlamePlumes"
	particles.position.y = 1.90 if sparks else 1.82
	particles.amount = 22 if sparks else 64
	particles.lifetime = 1.85 if sparks else 0.92
	particles.preprocess = particles.lifetime
	particles.fixed_fps = 60
	particles.visibility_aabb = AABB(Vector3(-2,-1,-2),Vector3(4,6,4))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.48,0.04,0.48)
	motion.direction = Vector3.UP
	motion.spread = 21 if sparks else 13
	motion.gravity = Vector3(0.23,0.65,0.1)
	motion.initial_velocity_min = 1.6 if sparks else 0.96
	motion.initial_velocity_max = 2.7 if sparks else 2.08
	motion.scale_min = 0.52 if sparks else 0.69
	motion.scale_max = 1.18
	var size := Curve.new()
	size.add_point(Vector2(0,0.54))
	size.add_point(Vector2(0.19,1.0))
	size.add_point(Vector2(0.57,0.68))
	size.add_point(Vector2(1,0.015))
	var curve := CurveTexture.new()
	curve.curve = size
	motion.scale_curve = curve
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0,0.24,0.64,1.0])
	colors.colors = PackedColorArray([Color("#fff3a6"),Color("#ffc54f"),Color("#ff7232"),Color("#d84b32")])
	var ramp := GradientTexture1D.new()
	ramp.gradient = colors
	motion.color_ramp = ramp
	particles.process_material = motion
	var shape := FACETS.new()
	var width := 0.047 if sparks else 0.242
	var height := 0.10 if sparks else 0.68
	for i in range(5):
		var a := Vector3(cos(i*TAU/5)*width,0,sin(i*TAU/5)*width)
		var b := Vector3(cos((i+1)*TAU/5)*width,0,sin((i+1)*TAU/5)*width)
		shape.face(Vector3(0,height*0.68,0),a,b,Color.WHITE)
		shape.face(Vector3(0,-height*0.32,0),b,a,Color.WHITE)
	var mesh := shape.finish()
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0,flame)
	particles.draw_pass_1 = mesh
	return particles

func make_mist() -> void:
	var sides := 72
	# Horizontal slices composite back-to-front from every supported camera.
	# Their transparent margins extend beyond the moving density field.
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in range(12):
		var height := Vector3.UP * (0.08 + layer * 0.32)
		for i in range(sides):
			var a := Vector3(cos(TAU*i/sides), 0, sin(TAU*i/sides))
			var b := Vector3(cos(TAU*(i+1)/sides), 0, sin(TAU*(i+1)/sides))
			for point: Vector3 in [a * 9.0, b * 9.0, a * 29.0, b * 9.0, b * 29.0, a * 29.0]:
				sheet.add_vertex(point + height)
	mist_wall.name = "ReturningMist"
	mist_wall.mesh = sheet.commit()
	mist_material.shader = MIST
	mist_wall.material_override = mist_material
	mist_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist_wall.visible = false
	add_child(mist_wall)

func update_light(amount: float, clock: float, dusk := false, dusk_progress := 0.0) -> void:
	var night := clampf(amount,0,1)
	var amber := 1.0 if dusk else (1.0-absf(night-0.53)/0.27)
	amber = clampf(amber,0,1)
	sun.light_color = Color("#ffe5c0").lerp(Color("#abbce1"),night).lerp(Color("#ff7b33"),amber)
	sun.light_energy = lerpf(0.93,0.48,night) + amber*0.13
	sun.rotation_degrees.x = lerpf(lerpf(-50,-36,night),-18,amber)
	sky.ambient_light_color = Color("#d6decb").lerp(Color("#8091bf"),night).lerp(Color("#c3a0a0"),amber*0.63)
	sky.ambient_light_energy = lerpf(0.56,0.48,night)
	sky.fog_light_color = Color("#9eafa0").lerp(Color("#475570"),night).lerp(Color("#b69a95"),amber*0.8)
	sky.background_color = sky.fog_light_color
	sky.fog_density = lerpf(0.004,0.008,night)+amber*0.0035
	sky.fog_height = 2.4
	sky.fog_height_density = 0.035
	hearth.light_energy = 0.93 + 3.2*night + sin(clock*7.9)*0.15 + sin(clock*12.8)*0.10
	mist_wall.visible = dusk
	if dusk:
		var progress := clampf(dusk_progress,0,1)
		var radius := lerpf(26,11.1,smoothstep(0.0,0.90,progress))
		mist_wall.scale = Vector3(radius/16.0, 1, radius/16.0)
		mist_material.set_shader_parameter("front_radius", radius)
		mist_material.set_shader_parameter("mass",lerpf(0.75,1.0,progress))

func building(kind: int, scale_factor: float = 1.0) -> Node3D:
	var model := Node3D.new()
	if building_meshes.has(kind):
		add_baked(model, building_meshes[kind])
		model.scale = Vector3.ONE * scale_factor
		return model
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
	building_meshes[kind] = merge_decor(model)
	model.scale = Vector3.ONE * scale_factor
	return model
