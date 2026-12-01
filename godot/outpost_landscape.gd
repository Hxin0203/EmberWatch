extends RefCounted

const FACETS = preload("res://world_mesh.gd")
const TERRAIN = preload("res://ink_ground.gdshader")
const WATER = preload("res://assets/shaders/stream_water.gdshader")

var rng := RandomNumberGenerator.new()
var placements := {}
var meshes := {}
var solid_material := FACETS.facet_material()
var ridge_material := FACETS.facet_material()

func setup(parent: Node3D, state, occlusion) -> void:
	rng.seed = 31811
	ridge_material.set_shader_parameter("distant_woodland", 1.0)
	make_channel(parent, state)
	for variant in range(4):
		meshes["pine%d" % variant] = pine_mesh(variant)
	meshes["boulder"] = boulder_mesh()
	meshes["pebble"] = meshes["boulder"]
	meshes["grass"] = grass_mesh()
	place_woodland(state)
	place_cliffs(state)
	place_ground_cover(state)
	for key: String in placements:
		var parts := key.split(":")
		var item := parts[0]
		var foreground := parts.size() == 1
		var transforms: Array = placements[key]
		var trees := foreground and item.begins_with("pine")
		var mask = occlusion.canopy_mask(transforms.size()) if trees else null
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[item]
		batch.instance_count = transforms.size()
		for i in range(transforms.size()):
			var tr: Transform3D = transforms[i]
			batch.set_instance_transform(i, tr)
			if trees:
				occlusion.track_pine(mask, i, tr.origin, tr * batch.mesh.get_aabb())
		var instances := MultiMeshInstance3D.new()
		# The forest never moves. Its per-tree visibility is updated on display frames.
		instances.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		instances.name = ("Canopy_" if trees else "Landscape_") + key.replace(":", "_")
		instances.multimesh = batch
		if trees:
			var canopy := FACETS.facet_material()
			canopy.set_shader_parameter("is_forest_batch", true)
			canopy.set_shader_parameter("canopy_mask", mask.texture)
			instances.material_override = canopy
		else:
			instances.material_override = solid_material if foreground else ridge_material
		if not foreground or item in ["grass", "pebble"]:
			instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instances)

# Beyond the ±26 m walkable square a foothill rises, followed by a second ridge.
# Ground continues behind it in every direction, including beyond the river.
func hill(p: Vector2) -> float:
	var edge := p.abs().max_axis_index()
	var span := absf(p[edge])
	var ridge := smoothstep(28.0, 48.0, span) * (3.4 + 1.8 * sin(p.x*0.22 + p.y*0.083) + 1.2*sin(p.y*0.31))
	return ridge + smoothstep(47.0, 78.0, span) * (7.0 + 4.0 * sin(p.x*0.096-p.y*0.11))

func make_channel(parent: Node3D, state) -> void:
	var land := SurfaceTool.new()
	land.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stream := SurfaceTool.new()
	stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each cross-section follows the exact collision river. Dedicated vertices on
	# both shores keep the beach, waterline and sloping banks joined at bends.
	var zs := PackedFloat32Array([-210,-110,-88,-72,-58,-50])
	for i in range(-44, 45):
		zs.append(float(i))
	zs.append_array(PackedFloat32Array([50,58,72,88,110,210]))
	var prev := PackedVector3Array()
	for z in zs:
		var center: float = state.river(z)
		var cross_section := PackedVector3Array()
		for x in [-210.,-110.,-80.,-62.,-50.,-42.,-36.,-30.,-26.,-22.,-19.]:
			cross_section.append(Vector3(x, hill(Vector2(x,z)), z))
		for d in [-3.8, -2.25, -1.52, -0.90, 0.0, 0.9, 1.52, 2.25, 3.8]:
			var x: float = center + d
			var bed := lerpf(-1.08, 0.0, smoothstep(0.7,2.25,absf(d)))
			# Continue the channel into the distant headwaters.
			cross_section.append(Vector3(x, hill(Vector2(x,z)) + bed, z))
		for x in [-6.,0.,7.,14.,22.,26.,30.,36.,42.,50.,62.,80.,110.,210.]:
			cross_section.append(Vector3(x, hill(Vector2(x,z)), z))
		if not prev.is_empty():
			for i in range(prev.size()-1):
				for p in [prev[i],prev[i+1],cross_section[i],prev[i+1],cross_section[i+1],cross_section[i]]:
					land.add_vertex(p)
			var a := Vector3(state.river(prev[0].z)-1.60,0,prev[0].z)
			var b := Vector3(state.river(prev[0].z)+1.60,0,prev[0].z)
			var c := Vector3(center-1.60,0,z)
			var d := Vector3(center+1.60,0,z)
			for q: Vector3 in [a,b,c,b,d,c]:
				q.y = hill(Vector2(q.x,q.z)) - 0.50
				stream.add_vertex(q)
		prev = cross_section
	for spec in [[land,TERRAIN,"RiverBasin"],[stream,WATER,"RiverSurface"]]:
		var builder: SurfaceTool = spec[0]
		builder.generate_normals()
		builder.index()
		var instance := MeshInstance3D.new()
		instance.name = spec[2]
		instance.mesh = builder.commit()
		var mat := ShaderMaterial.new()
		mat.shader = spec[1]
		instance.material_override = mat
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)

func place(kind: String, p: Vector2, size: Vector3, angle: float, height: float) -> void:
	if not placements.has(kind):
		placements[kind] = []
	var basis := Basis(Vector3.UP, angle).scaled_local(size)
	placements[kind].append(Transform3D(basis, Vector3(p.x, height, p.y)))

func place_woodland(state) -> void:
	for z in range(-68, 69, 4):
		for x in range(-68, 69, 4):
			var p := Vector2(x+rng.randf_range(-1.65,1.65),z+rng.randf_range(-1.65,1.65))
			var span := maxf(absf(p.x),absf(p.y))
			if span < 29.0:
				if p.length() < 11.2 or minf(absf(p.x),absf(p.y)) < 2.35 or absf(p.x-state.river(p.y)) < 2.7:
					continue
				if state.sites.any(func(s: Dictionary) -> bool: return p.distance_squared_to(s.pos) < 3.7):
					continue
				if rng.randf() < 0.24:
					place("boulder",p,Vector3.ONE*rng.randf_range(0.5,1.05),rng.randf()*TAU,0)
					continue
			elif span > 47.0 and rng.randf() < 0.48:
				continue
			var variant := rng.randi_range(0,3)
			var size := rng.randf_range(3.0,5.6) if span < 31 else rng.randf_range(4.0,8.2)
			var key := "pine%d" % variant
			if span >= 31:
				key += ":far"
			place(key,p,Vector3(size,size*rng.randf_range(0.87,1.16),size),rng.randf()*TAU,hill(p))

func place_cliffs(_state) -> void:
	# Leave a visible rise just beyond the walkable edge. Two broken banks of rock
	# on each side overlap at each corner, with forest behind their silhouettes.
	for side in range(4):
		for layer in range(2):
			for along in range(-51, 52, 4):
				var distance := 34.5 + layer * 9.4 + 1.9*sin(along*0.19 + side*2.1) + rng.randf_range(-1.2,1.2)
				var p := Vector2(along+rng.randf_range(-1.7,1.7), distance).rotated(side*PI/2)
				var size := Vector3(rng.randf_range(3.4,6.1),rng.randf_range(2.9,6.1),rng.randf_range(2.3,4.8))
				place("boulder:far",p,size,rng.randf_range(-0.5,0.5)+side*PI*0.5,hill(p)-0.35)

func place_ground_cover(state) -> void:
	for i in range(670):
		var p := Vector2(rng.randf_range(-29.,29.),rng.randf_range(-29.,29.))
		if p.length() < 2.5 or absf(p.x-state.river(p.y)) < 2.25:
			continue
		var path := minf(absf(p.x-0.45*sin(p.y*0.32)),absf(p.y-0.66*sin(p.x*0.22)))
		if path < 1.33 or (p.length()<6.0 and path<2.4):
			var size := rng.randf_range(0.11,0.27)
			place("pebble",p,Vector3(size, size*0.43, size*0.68),rng.randf()*TAU,-0.018)
		elif p.length() > 4.8:
			for j in range(rng.randi_range(2,6)):
				var point := p+Vector2(rng.randfn(0,0.29),rng.randfn(0,0.26))
				var factor := rng.randf_range(0.48,1.2)
				place("grass",point,Vector3.ONE*factor,rng.randf()*TAU,0.0)
	for i in range(57):
		var angle := i * TAU / 57 + rng.randf_range(-0.017,0.017)
		var p := Vector2(cos(angle),sin(angle)) * rng.randf_range(5.6,6.0)
		var size := rng.randf_range(0.10,0.27)
		place("pebble",p,Vector3(size*1.4,size*0.39,size),-angle,-0.012)

func stem(builder, base: Vector3, tip: Vector3, radius: float, end_radius: float, tint: Color) -> void:
	var axis := (tip - base).normalized()
	var right := axis.cross(Vector3.FORWARD if absf(axis.z)<0.85 else Vector3.RIGHT).normalized()
	var forward := right.cross(axis)
	for i in range(6):
		var a := (right*cos(i*TAU/6) + forward*sin(i*TAU/6))
		var b := (right*cos((i+1)*TAU/6) + forward*sin((i+1)*TAU/6))
		var color := tint.lightened(0.026 * (i % 3))
		builder.face(base+a*radius,base+b*radius,tip+a*end_radius,color)
		builder.face(base+b*radius,tip+b*end_radius,tip+a*end_radius,color)

func pine_mesh(variant: int) -> ArrayMesh:
	var b := FACETS.new()
	var foliage: Color = [Color("#40694e"),Color("#355a51"),Color("#657849"),Color("#806b46")][variant]
	var bark := Color("#665144") if variant != 2 else Color("#79705a")
	var lean: float = [-0.035,0.117,0.042,-0.105][variant]
	var trunk_tip := Vector3(lean,0.98,0.022)
	stem(b,Vector3.ZERO,trunk_tip,0.057,0.013,bark)
	# Needle fans grow from branches at irregular heights and overlap their
	# neighbours; individual pointed tips break each tier's outer contour.
	var layers: int = [4,5,3,4][variant]
	for tier in range(layers):
		var level := float(tier)/layers
		var height := 0.285 + 0.65*level
		var radius := lerpf(0.305,0.095,level) * (1.2 if variant==2 else 1.0)
		var fans := 6 if variant!=1 else 5
		for i in range(fans):
			var angle := i * TAU/fans + tier*1.12 + 0.13*sin(i*2.73+variant)
			var dir := Vector3(cos(angle),0,sin(angle))
			var side := Vector3(-dir.z,0,dir.x)
			var extent := radius*(0.81+0.26*(0.5+0.5*sin(variant*3.0+i*1.83+tier)))
			var anchor := Vector3(lean*height,height,0.015*height)
			var neck := anchor + dir*extent*0.33 + Vector3.UP*0.055
			if tier==0:
				stem(b,anchor-Vector3.UP*0.06,neck+dir*extent*0.42,0.014,0.0055,bark)
			var ridge := neck+Vector3.UP*(0.14+0.035*(1.0-level))+dir*extent*0.04
			var left := neck+dir*extent*0.40-side*extent*0.45
			var right := neck+dir*extent*0.38+side*extent*0.45
			var tip := anchor+dir*extent-Vector3.UP*(0.032+0.054*(0.5+0.5*sin(angle*2.7)))
			var belly := (left+right)*0.5-Vector3.UP*0.038
			var back := anchor-dir*extent*0.16+Vector3.UP*0.025
			var c := foliage.lightened(tier*0.024 + (i%3)*0.023)
			var middle := (ridge+belly)*0.5
			for face in [[ridge,tip,left,c],[ridge,right,tip,c.lightened(0.038)],[ridge,left,back,c.darkened(0.08)],[ridge,back,right,c],[belly,left,tip,c.darkened(0.24)],[belly,tip,right,c.darkened(0.22)],[belly,right,back,c.darkened(0.18)],[belly,back,left,c.darkened(0.19)]]:
				outside_face(b,face[0],face[1],face[2],middle,face[3])
	stem(b,trunk_tip-Vector3.UP*0.19,trunk_tip+Vector3.UP*0.10,0.070,0.001,foliage.lightened(0.11))
	return b.finish()

func outside_face(b, a: Vector3, c: Vector3, d: Vector3, center: Vector3, tint: Color) -> void:
	if (d-a).cross(c-a).dot(a-center) < 0:
		b.face(a,d,c,tint)
	else:
		b.face(a,c,d,tint)

func boulder_mesh() -> ArrayMesh:
	var b := FACETS.new()
	var base := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in range(7):
		var angle := i*TAU/7
		var dir := Vector3(cos(angle),0,sin(angle))
		base.append(dir*(0.77+0.17*sin(i*4.5))-Vector3.UP*0.18)
		rim.append(dir*(0.59+0.16*sin(i*2.1))+Vector3(0.11,0.54+0.13*cos(i),0.08))
	var center := Vector3(0.08,0.83,-0.07)
	for i in range(7):
		var j := (i+1)%7
		var color := Color("#67695e").lightened((i%3)*0.055)
		b.face(base[i],base[j],rim[i],color.darkened(0.13))
		b.face(base[j],rim[j],rim[i],color)
		b.face(center,rim[i],rim[j],color.lerp(Color("#9b9d73"),0.4))
	return b.finish()

func grass_mesh() -> ArrayMesh:
	var b := FACETS.new()
	for i in range(7):
		var angle := i*2.39
		var out := Vector3(cos(angle),0,sin(angle))
		var side := Vector3(-out.z,0,out.x)*0.042
		var foot := out*(0.05+0.02*(i%3))
		var middle := foot+out*0.047+Vector3.UP*(0.13+0.035*(i%3))
		var tip := foot+out*(0.15+0.034*(i%2))+Vector3.UP*(0.21+0.08*(i%3))
		var tint: Color = [Color("#6f824f"),Color("#97a06b"),Color("#b59a5e")][i%3]
		for edge in [-1,1]:
			outside_face(b,foot-side,middle,foot+side,foot+out*edge,tint.darkened(0.16))
			outside_face(b,foot+side,middle,tip,foot+out*edge,tint)
			outside_face(b,foot-side,tip,middle,foot+out*edge,tint.lightened(0.04))
	return b.finish()
