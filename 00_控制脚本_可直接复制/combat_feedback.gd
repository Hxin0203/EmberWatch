extends Node3D

const CAPACITY := 384
const COLORS := {"gather": "e2c182", "bank": "f2dc9d", "build": "b99c76", "arrow": "ffdc8d",
	"ember": "ff8035", "guard": "f5ffe1", "trap": "ffa542", "dash": "fff0bf", "spear": "83ffeb",
	"enemy": "c573a3", "death": "e9a1ae", "spawn": "967daa", "blast": "ff9b48"}

var chips := MultiMesh.new()
var particles: Array[Dictionary] = []
var sequence := 0
var sweep: ArrayMesh

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var crystal := PrismMesh.new()
	crystal.size = Vector3(1.0, 1.0, 1.0)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	crystal.material = paint
	chips.transform_format = MultiMesh.TRANSFORM_3D
	chips.use_colors = true
	chips.mesh = crystal
	chips.instance_count = CAPACITY
	chips.visible_instance_count = 0
	chips.custom_aabb = AABB(Vector3(-34, -2, -34), Vector3(68, 14, 68))
	var cloud := MultiMeshInstance3D.new()
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.multimesh = chips
	add_child(cloud)
	sweep = make_sweep()
	set_process(false)

func cue(origin: Vector2, target: Vector2, kind: String) -> void:
	var start := Vector3(origin.x, 0.85, origin.y)
	var end := Vector3(target.x, 0.88, target.y)
	if kind == "strike":
		var arc := MeshInstance3D.new()
		arc.mesh = sweep
		arc.material_override = sweep.surface_get_material(0).duplicate()
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arc.position = start - Vector3.UP * 0.12
		arc.rotation.y = atan2(target.x - origin.x, target.y - origin.y)
		var radius := start.distance_to(end) / 2.6
		arc.scale = Vector3(radius,1,radius)
		add_child(arc)
		var fade := arc.create_tween()
		fade.set_parallel(true)
		fade.tween_property(arc, "rotation:y", arc.rotation.y - 0.44, 0.124)
		fade.tween_property(arc.material_override, "albedo_color:a", 0.0, 0.14).set_ease(Tween.EASE_IN)
		fade.chain().tween_callback(arc.queue_free)
		return
	var tint := Color(COLORS.get(kind, "efbd81"))
	if kind in ["arrow", "spear", "guard", "dash", "enemy"] and start.distance_squared_to(end) > 0.02:
		if kind == "arrow":
			start.y = 3.02
		elif kind == "spear":
			start.y = 1.40
		var direction := start.direction_to(end)
		var life := clampf(start.distance_to(end) / 30.0, 0.075, 0.24)
		var orientation := Basis(Quaternion(Vector3.UP, direction))
		var velocity := (end - start) / life
		add_chip(start, velocity, Vector3(.068,1.14,.068), orientation, tint, life, true)
		if kind in ["arrow", "spear"]:
			add_chip(start + direction * 0.55, velocity, Vector3(.17,.33,.16), orientation, tint.lightened(0.24), life, true)
		return
	var count := 7 if kind in ["death", "build", "blast"] else 4
	var wide := kind in ["death", "blast", "build", "ember", "trap"]
	sequence += 1
	for i in count:
		var angle := TAU * i / count + sequence * 0.63
		var radial := Vector3(sin(angle), 0, cos(angle))
		var launch := radial * (2.5 if wide else 1.25) + Vector3.UP * (2.1 + 0.48 * (i % 4))
		var size := 0.17 if wide else 0.095
		start = Vector3(target.x, 0.76 if kind == "death" else 0.22, target.y)
		if kind == "build":
			start += radial * 0.85
		add_chip(start,launch,Vector3(size,size*1.7,size),Basis(Vector3.UP, angle),
			tint.lightened(0.075 * (i % 3)), 0.36 + 0.046 * (i%4), false)

func add_chip(at: Vector3, velocity: Vector3, size: Vector3, orientation: Basis, tint: Color,
		life: float, projectile: bool) -> void:
	if particles.size() >= CAPACITY:
		return
	particles.append({"at": at, "velocity": velocity, "size": size, "orientation": orientation,
		"tint": tint, "left": life, "life": life, "projectile": projectile})
	set_process(true)

func _process(delta: float) -> void:
	for i in range(particles.size()-1, -1, -1):
		var p: Dictionary = particles[i]
		p.left -= delta
		if p.left <= 0:
			particles.remove_at(i)
			continue
		if not p.projectile:
			p.velocity.y -= delta * 12.0
			p.orientation = Basis(Vector3.RIGHT, delta * 4.0) * p.orientation
		p.at += p.velocity * delta
	for i in particles.size():
		var p: Dictionary = particles[i]
		var k := 1.0 if p.projectile else maxf(0.06, p.left / p.life)
		var shape: Basis = p.orientation * Basis.from_scale(p.size * k)
		chips.set_instance_transform(i, Transform3D(shape, p.at))
		chips.set_instance_color(i, p.tint)
	chips.visible_instance_count = particles.size()
	if particles.is_empty():
		set_process(false)

func damage(point: Vector2, amount: float) -> void:
	var label := Label3D.new()
	label.text = str(roundi(amount))
	label.font_size = 46
	label.outline_size = 8
	label.pixel_size = 0.007
	label.modulate = Color("#ffdd9a")
	label.outline_modulate = Color("#45333d")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(point.x, 1.52, point.y)
	add_child(label)
	var fade := label.create_tween().set_parallel()
	fade.tween_property(label, "position:y", 2.32, 0.43).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_property(label, "modulate:a", 0.0, 0.19).set_delay(0.24)
	fade.tween_property(label, "outline_modulate:a", 0.0, 0.19).set_delay(0.24)
	fade.chain().tween_callback(label.queue_free)

func make_sweep() -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip.set_material(material)
	for i in 22:
		for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
			var t: float = (i + corner.x) / 22.0
			var angle := lerpf(-1.18, 1.05, t)
			var width := sin(PI * t) * 0.29
			var radius := 2.17 - width * corner.y
			strip.set_color(Color(1.0, 0.86, 0.51, sin(PI*t) * (0.22 if corner.y else 0.91)))
			strip.add_vertex(Vector3(sin(angle)*radius, 0.36 * sin(angle+0.24), cos(angle)*radius))
	return strip.commit()
