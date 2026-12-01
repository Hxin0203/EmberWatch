extends RefCounted

# Colors and light-emitting faces are vertex attributes. Roof tiles, posts and
# trim can share one surface without losing the imported tower's palette.
const FACET_SHADER = preload("res://assets/shaders/faceted_world.gdshader")

var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func face(a: Vector3, b: Vector3, c: Vector3, tint: Color, glow := 0.0) -> void:
	# Godot front faces are clockwise.
	var normal := (c - a).cross(b - a).normalized()
	surface.set_normal(normal)
	surface.set_color(tint)
	surface.set_uv2(Vector2(glow, 0))
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func finish() -> ArrayMesh:
	surface.index()
	return surface.commit()

static func facet_material() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = FACET_SHADER
	return result

func append_piece(mesh: MeshInstance3D, transform: Transform3D) -> void:
	if mesh.mesh == null:
		return
	for index in range(mesh.mesh.get_surface_count()):
		var mat := mesh.get_active_material(index) as BaseMaterial3D
		var tint := mat.albedo_color if mat != null else Color.WHITE
		var glow := mat.emission_energy_multiplier if mat != null and mat.emission_enabled else 0.0
		var arrays := mesh.mesh.surface_get_arrays(index)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := indices.size() if not indices.is_empty() else verts.size()
		var normal_basis := transform.basis.inverse().transposed()
		for j in range(0, count - 2, 3):
			var tri := PackedInt32Array([j, j+1, j+2])
			if not indices.is_empty():
				tri = PackedInt32Array([indices[j], indices[j+1], indices[j+2]])
			var fallback := (verts[tri[2]] - verts[tri[0]]).cross(verts[tri[1]] - verts[tri[0]]).normalized()
			for k in tri:
				surface.set_normal((normal_basis * (normals[k] if not normals.is_empty() else fallback)).normalized())
				surface.set_color(tint)
				surface.set_uv2(Vector2(glow, 0))
				surface.add_vertex(transform * verts[k])

func collect(root: Node3D, inherited: Transform3D = Transform3D.IDENTITY) -> void:
	for child in root.get_children():
		if child is Node3D:
			var local: Transform3D = inherited * child.transform
			if child is MeshInstance3D:
				append_piece(child, local)
			collect(child, local)
