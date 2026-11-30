extends Node3D

@export var focus_material: ShaderMaterial
@onready var marker: Label3D = $Marker

func set_focused(active: bool) -> void:
	# Keep each prop's original material and its occlusion by the forest.
	for piece in get_children():
		if piece is MeshInstance3D:
			piece.material_overlay = focus_material if active else null
	marker.no_depth_test = active
