extends Node3D

const MODELS := {
	"keeper": preload("res://assets/actors/keeper.glb"),
	"shade": preload("res://assets/actors/shade.glb"),
	"brute": preload("res://assets/actors/brute.glb"),
	"lancer": preload("res://assets/actors/lancer.glb"),
	"runner": preload("res://assets/actors/runner.glb"),
	"boss": preload("res://assets/actors/boss.glb"),
}
const FIELD = preload("res://assets/shaders/field_actor.gdshader")
const FEET := [&"ForeL", &"ForeR", &"HindL", &"HindR"]
const SHINS := [&"ForeLShin", &"ForeRShin", &"HindLShin", &"HindRShin"]

static var fabric: ShaderMaterial
static var white: StandardMaterial3D
var species: String
var rig: Skeleton3D
var skin: MeshInstance3D
var joints: Dictionary[StringName, int] = {}
var stride := 0.0
var clock := 0.0
var pace := 0.0
var flash_left := 0.0

func setup(kind: String) -> void:
	species = kind
	var model: Node3D = MODELS[kind].instantiate()
	add_child(model)
	rig = model.find_children("*", "Skeleton3D", true, false).front()
	skin = model.find_children("*", "MeshInstance3D", true, false).front()
	for i in rig.get_bone_count():
		joints[rig.get_bone_name(i)] = i
	if fabric == null:
		fabric = ShaderMaterial.new()
		fabric.shader = FIELD
		white = StandardMaterial3D.new()
		white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		white.albedo_color = Color.WHITE
	skin.material_override = fabric

func turn(bone: StringName, pitch: float, yaw: float = 0.0, roll: float = 0.0) -> void:
	var id := joints[bone]
	var rest := rig.get_bone_rest(id).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(id, rest * Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func lift(bone: StringName, offset: Vector3) -> void:
	var id := joints[bone]
	rig.set_bone_pose_position(id, rig.get_bone_rest(id).origin + offset)

func impact() -> void:
	flash_left = 0.08
	skin.material_override = white

func pose_keeper(delta: float, distance: float, cooldown: float, dash: float) -> void:
	clock += delta
	# Phase accumulates from real displacement, including load and wall sliding.
	stride = fmod(stride + distance * TAU / 2.65, TAU)
	var speed := minf(distance / delta / 7.4, 1.0) if delta > 0.0 else 0.0
	pace = lerpf(pace, speed, 1.0 - exp(-15.0 * delta))
	var left := sin(stride) * pace
	var right := -left
	var breath := sin(clock * 2.6) * 0.012
	var slash := 0.0
	if cooldown > 0.0:
		var phase := 1.0 - clampf(cooldown / 0.36, 0.0, 1.0)
		# At full reach the same pose holds briefly while the target recoils.
		slash = smoothstep(0.0, 0.16, phase) * (1.0 - smoothstep(0.31, 0.97, phase))
	turn(&"ThighL", -left * 0.79)
	turn(&"ThighR", -right * 0.79)
	turn(&"ShinL", maxf(0.0, right) * 0.72)
	turn(&"ShinR", maxf(0.0, left) * 0.72)
	lift(&"Hips", Vector3(0.024 * cos(stride) * pace, breath + absf(left) * 0.048, 0.0))
	turn(&"Chest", 0.11 * pace + 0.22 * float(dash > 0.0), -0.45 * slash, -left * 0.045)
	turn(&"Head", -0.06 * pace, 0.16 * slash)
	turn(&"ArmL", left * 0.36, 0.0, -0.05)
	turn(&"ArmR", right * 0.40 + slash * 0.83, -slash * 1.15, 0.11 - slash * 0.20)
	turn(&"Cape", 0.12 * pace + 0.30 * float(dash > 0.0) + 0.06 * sin(stride - 0.6) * pace,
		left * 0.06, -left * 0.026)
	turn(&"Lantern", -0.29 * sin(stride - 0.55) * pace, 0.0, left * 0.12)

func pose_enemy(enemy: Dictionary, delta: float, distance: float) -> void:
	clock += delta
	stride = fmod(stride + distance * (4.7 if species == "shade" else 3.0), TAU)
	pace = lerpf(pace, clampf(distance / maxf(delta, 0.001) / 2.4, 0, 1), 1.0 - exp(-12.0 * delta))
	flash_left = maxf(0.0, flash_left - delta)
	var charge: float = enemy.get("fuse", 0.0)
	var blink := charge > 0.0 and sin(charge * 35.0) > 0.25
	skin.material_override = white if flash_left > 0.0 or blink else fabric
	var beat := sin(clock * 2.7)
	var swing := sin(stride) * pace
	match species:
		"lancer":
			lift(&"Mantle", Vector3.UP * (beat * 0.083))
			turn(&"Mantle", 0.11 * pace, 0.0, swing * 0.05)
			turn(&"Skull", -0.08 * pace)
			var throw_progress := clampf(float(enemy.cooldown) / 1.24, 0, 1)
			turn(&"Spear", 0.12 * beat + throw_progress * 1.12, -0.28 * throw_progress)
		"runner":
			var amount := (1.0 - charge / 0.67) if charge > 0.0 else 0.0
			var pulse := 1.0 + 0.045 * sin(clock * 5.3) + amount * 0.46
			rig.set_bone_pose_scale(joints[&"Bladder"], Vector3(pulse, 1.0 + (pulse-1.0)*0.74, pulse))
			turn(&"Bladder", swing * 0.11, 0.0, swing * 0.07)
			turn(&"ClawL", swing * 0.52)
			turn(&"ClawR", -swing * 0.52)
		_:
			var amp := 0.62 if species == "shade" else 0.37
			for i in FEET.size():
				var step := sin(stride + [0.0, PI, PI+0.55, 0.55][i]) * pace
				turn(FEET[i], step * amp)
				turn(SHINS[i], maxf(0, -step) * 0.48)
			turn(&"Spine", -swing * 0.10, 0.0, swing * 0.025)
			lift(&"Spine", Vector3.UP * (absf(swing)*0.05 + beat*0.012))
			turn(&"Skull", swing * 0.13 - 0.17 * flash_left / 0.08)
			turn(&"Tail", 0.055 * beat, sin(stride-0.7)*pace*0.24 + sin(clock*1.9)*0.11)
