extends Node3D

const STATE = preload("res://run_state.gd")
const ACTOR = preload("res://actor_art.gd")

var visual := ACTOR.new()

func _ready() -> void:
	visual.setup("keeper")
	add_child(visual)

func movement(camera: Camera3D) -> Vector2:
	var input := Input.get_vector("west", "east", "north", "south")
	if input.is_zero_approx():
		return Vector2.ZERO
	var axes := camera.global_basis
	var right := Vector3(axes.x.x, 0.0, axes.x.z).normalized()
	var back := Vector3(axes.z.x, 0.0, axes.z.z).normalized()
	# In perspective, straight down on the screen follows a different ground
	# line when the player is off centre during a camera pan. Keep x/depth fixed.
	var local := camera.to_local(global_position)
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE and local.z < -camera.near:
		back = (back + right * (local.x / local.z) * axes.z.dot(back)).normalized()
	var direction := right * input.x + back * input.y
	return Vector2(direction.x, direction.z).normalized() * input.length()

func update_pose(state: STATE, delta: float, snap: bool = false) -> void:
	var previous := Vector2(position.x, position.z)
	var distance := previous.distance_to(state.hero)
	position = Vector3(state.hero.x, state.ground_height(state.hero), state.hero.y)
	var heading := atan2(state.aim.x, state.aim.y)
	if snap:
		rotation.y = heading
		visual.pose_keeper(0.0, 0.0, state.attack_cooldown, state.dash_active)
		reset_physics_interpolation()
	else:
		rotation.y = lerp_angle(rotation.y, heading, 1.0 - exp(-15.0 * delta))
		visual.pose_keeper(delta, distance, state.attack_cooldown, state.dash_active)
