extends Camera3D

const PITCHES: Array[float] = [50.0, 42.0, 35.0]
const YAW_OFFSETS: Array[float] = [40.0, 0.0, 40.0]

@export_enum("A · 50°", "B · 42°", "C · 35°") var preset := 1
@export_range(0.0, 360.0) var yaw_degrees := 0.0
@export_range(1.0, 80.0, 0.1) var distance := 26.0
@export_range(0.01, 1.0, 0.01) var response_seconds := 0.20
@export_range(0.0, 10.0, 0.1) var look_ahead := 2.2
@export_range(0.0, 5.0, 0.05) var aim_height := 0.55

var ground_focus := Vector2.ZERO

func _ready() -> void:
	# The camera already follows an interpolated target once per displayed frame.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func set_preset(index: int) -> void:
	assert(index >= 0 and index < PITCHES.size())
	preset = index
	compose()

func follow(target: Node3D, delta: float) -> void:
	var rendered := target.get_global_transform_interpolated().origin
	var ground := Vector2(rendered.x, rendered.z)
	ground_focus = ground_focus.lerp(ground, 1.0 - exp(-delta / response_seconds))
	compose()

func snap_to(ground: Vector2) -> void:
	ground_focus = ground
	compose()

func compose() -> void:
	var pitch := deg_to_rad(PITCHES[preset])
	var yaw := deg_to_rad(yaw_degrees + YAW_OFFSETS[preset])
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var aim := Vector3(ground_focus.x, aim_height, ground_focus.y) - back * look_ahead
	var offset := (back * cos(pitch) + Vector3.UP * sin(pitch)) * distance
	look_at_from_position(aim + offset, aim, Vector3.UP)
