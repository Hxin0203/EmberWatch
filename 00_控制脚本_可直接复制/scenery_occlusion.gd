extends RefCounted

# Keep the original material and surface assignments, including shared GLB materials.
# Only pieces crossing a protected actor's line of sight switch to a faded variant.
const INTERVAL := 1.0 / 24.0
const MARGIN := 0.42
const MAX_CUTOUTS := 16
const OPACITY := [1.0, 0.70, 0.40, 0.20, 0.08]

class Blocker:
	var root: Node3D
	var bounds: AABB
	var pieces: Array[MeshInstance3D] = []

class FadingPart:
	var mesh: MeshInstance3D
	var whole: Material
	var surface_overrides: Array[Material] = []
	var level := 0

	func _init(part: MeshInstance3D) -> void:
		mesh = part
		whole = part.material_override
		if whole == null:
			for i in range(part.mesh.get_surface_count()):
				surface_overrides.append(part.get_surface_override_material(i))

class CanopyMask:
	var pixels: Image
	var texture: ImageTexture
	var dirty := false

	func _init(count: int) -> void:
		pixels = Image.create_empty(count, 1, false, Image.FORMAT_R8)
		pixels.fill(Color.BLACK)
		texture = ImageTexture.create_from_image(pixels)

class ForestPine:
	var mask: CanopyMask
	var index: int
	var position: Vector3
	var bounds: AABB
	var level := 0

var pines: Array[ForestPine] = []
var masks: Array[CanopyMask] = []
var faceted_variants: Dictionary[Material, Array] = {}

func canopy_mask(count: int) -> CanopyMask:
	var mask := CanopyMask.new(count)
	masks.append(mask)
	return mask

func track_pine(mask: CanopyMask, index: int, position: Vector3, bounds: AABB) -> void:
	var pine := ForestPine.new()
	pine.mask = mask
	pine.index = index
	pine.position = position
	pine.bounds = bounds.grow(0.16)
	pines.append(pine)

var blockers: Dictionary[int, Blocker] = {}
var fading: Dictionary[int, FadingPart] = {}
var variants: Dictionary[BaseMaterial3D, Array] = {}
var time_left := 0.0

func track(root: Node3D) -> void:
	var id := root.get_instance_id()
	if not blockers.has(id):
		root.tree_exiting.connect(func() -> void: blockers.erase(id), CONNECT_ONE_SHOT)
	var group := Blocker.new()
	group.root = root
	var inverse := root.global_transform.affine_inverse()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		var bounds := (inverse * part.global_transform) * part.get_aabb()
		group.bounds = bounds if group.pieces.is_empty() else group.bounds.merge(bounds)
		group.pieces.append(part)
	blockers[id] = group

func is_due(delta: float) -> bool:
	time_left -= delta
	if time_left > 0.0:
		return false
	time_left = INTERVAL + maxf(time_left, -INTERVAL * 0.5)
	return true

func update(eye: Vector3, subjects: PackedVector3Array) -> void:
	var hits: Dictionary[int, bool] = {}
	var covered_points: Dictionary[Vector3, bool] = {}
	for pine in pines:
		var hide := false
		for point in subjects:
			if pine.bounds.intersects_segment(eye,point) != null:
				hide = true
				break
		var level := clampi(pine.level + (1 if hide else -1),0,OPACITY.size()-1)
		if level != pine.level:
			pine.level = level
			pine.mask.pixels.set_pixel(pine.index, 0, Color(1.0 - OPACITY[level], 0, 0))
			pine.mask.dirty = true
	for mask in masks:
		if mask.dirty:
			mask.texture.update(mask.pixels)
			mask.dirty = false
	for group: Blocker in blockers.values():
		if not group.root.is_visible_in_tree():
			continue
		var outer := (group.root.global_transform * group.bounds).grow(MARGIN)
		for point in subjects:
			if outer.intersects_segment(eye, point) == null:
				continue
			for piece in group.pieces:
				var bounds := (piece.global_transform * piece.get_aabb()).grow(MARGIN)
				if bounds.intersects_segment(eye, point) == null:
					continue
				var id := piece.get_instance_id()
				hits[id] = true
				covered_points[point] = true
				if not fading.has(id):
					fading[id] = FadingPart.new(piece)

	for id: int in fading.keys():
		var part := fading[id]
		if not is_instance_valid(part.mesh):
			fading.erase(id)
			continue
		var next := clampi(part.level + (1 if hits.has(id) else -1), 0, OPACITY.size() - 1)
		if next != part.level:
			part.level = next
			apply_level(part)
		if next == 0:
			fading.erase(id)
	if not covered_points.is_empty() and not faceted_variants.is_empty():
		var spheres := PackedVector4Array()
		for point in subjects:
			if covered_points.has(point):
				spheres.append(Vector4(point.x, point.y, point.z, 0.86))
				if spheres.size() == MAX_CUTOUTS:
					break
		var count := spheres.size()
		spheres.resize(MAX_CUTOUTS)
		for levels: Array in faceted_variants.values():
			for material: ShaderMaterial in levels:
				if material != null:
					material.set_shader_parameter("actor_count", count)
					material.set_shader_parameter("actor_spheres", spheres)

func apply_level(part: FadingPart) -> void:
	if part.whole != null:
		part.mesh.material_override = material_at(part.whole, part.level)
		return
	for i in range(part.surface_overrides.size()):
		var original := part.surface_overrides[i]
		var active := original if original != null else part.mesh.mesh.surface_get_material(i)
		var material := material_at(active, part.level) if part.level > 0 else original
		part.mesh.set_surface_override_material(i, material)

func material_at(original: Material, level: int) -> Material:
	if level > 0 and original is ShaderMaterial and original.shader == preload("res://assets/shaders/faceted_world.gdshader"):
		if not faceted_variants.has(original):
			var levels := []
			levels.resize(OPACITY.size())
			faceted_variants[original] = levels
		if faceted_variants[original][level] == null:
			var copy: ShaderMaterial = original.duplicate()
			copy.set_shader_parameter("fade_out",1.0-OPACITY[level])
			faceted_variants[original][level] = copy
		return faceted_variants[original][level]
	if level == 0 or not original is BaseMaterial3D:
		return original
	var base := original as BaseMaterial3D
	if not variants.has(base):
		variants[base] = []
		variants[base].resize(OPACITY.size())
	if variants[base][level] == null:
		var copy := base.duplicate() as BaseMaterial3D
		copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		copy.albedo_color.a = base.albedo_color.a * OPACITY[level]
		variants[base][level] = copy
	return variants[base][level]
