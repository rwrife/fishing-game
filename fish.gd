extends Node3D

const SPECIES := ["largemouth", "smallmouth", "spotted", "perch", "bluegill", "trout", "crappie"]
const BEAT := [15.4, 17.8, 17.1, 19.6, 21.1, 18.8, 17.3]
const SPINE := [&"Spine1", &"Spine2", &"Spine3", &"Spine4", &"Peduncle", &"Tail", &"TailTip"]
const BEND := [0.042, 0.107, 0.181, 0.247, 0.258, 0.303, 0.255]

var species := -1
var model: Node3D
var bones: Skeleton3D
var grip: Vector3
var belly: Vector3


func _ready() -> void:
	if species < 0:
		set_species(0)


func set_species(index: int) -> void:
	if index < 0 or index >= SPECIES.size():
		push_error("Unknown fish species: %d" % index)
		return
	if index == species:
		return
	species = index
	if model:
		model.hide()
		model.queue_free()
	# Only the displayed catch needs resident meshes and mip chains on the web.
	var path: String = "res://art/fish/" + SPECIES[index]
	model = load(path + ".glb").instantiate()
	bones = model.get_node("Fish/Skeleton3D")
	var mesh: MeshInstance3D = bones.get_node("Anatomy")
	# A wild fish and a hooked fish can share the same mesh and atlas.
	for i in mesh.mesh.get_surface_count():
		var original := mesh.mesh.surface_get_material(i)
		if original is ShaderMaterial: continue
		var mat := ShaderMaterial.new()
		mat.resource_name = original.resource_name
		if original.resource_name == &"Fins":
			mat.shader = preload("res://art/fish/fins.gdshader")
			# Keep translucent fins in front of the water's screen-space refraction pass.
			mat.render_priority = 1
		else:
			mat.shader = preload("res://art/fish/skin.gdshader")
		mat.set_shader_parameter("atlas", load(path + ".webp"))
		mat.set_shader_parameter("relief", load(path + "_normal.webp"))
		mesh.mesh.surface_set_material(i, mat)
	add_child(model)
	var anchors: Dictionary = mesh.get_meta("extras")
	grip = Vector3(0.974, -anchors.grip_depth, 0)
	belly = Vector3(0.42, -anchors.belly_depth, 0)


func _anchor(joint: StringName, point: Vector3) -> Vector3:
	var i := bones.find_bone(joint)
	return bones.get_bone_global_pose(i) * (bones.get_bone_global_rest(i).affine_inverse() * point)


func lip_anchor() -> Vector3:
	return _anchor(&"Jaw", grip)


func belly_anchor() -> Vector3:
	return _anchor(&"Spine3", belly)


func _bend(joint: StringName, yaw: float, pitch := 0.0, roll := 0.0) -> void:
	# Express each bend in fish axes, independent of the Blender bone roll.
	var i := bones.find_bone(joint)
	var axis := bones.get_bone_global_rest(i).basis.get_rotation_quaternion()
	var rest := bones.get_bone_rest(i).basis.get_rotation_quaternion()
	var bend := Quaternion.from_euler(Vector3(roll, yaw, pitch))
	bones.set_bone_pose_rotation(i, rest * axis.inverse() * bend * axis)


func animate(clock: float, resting: bool) -> void:
	var beat: float = clock * BEAT[species]
	var t := clock + species * 0.81
	var breath := beat * 0.38 + 0.45 * sin(2.71 * t)
	var phase := beat + 0.68 * sin(3.2 * t) + 0.39 * sin(5.51 * t)
	# Modulate the intervals as well as the strength. A short recoil sometimes
	# follows a strong kick; these envelopes can be sampled at any clock value.
	var cycle := 3.45 * t + 0.87 * sin(1.76 * t) + 0.37 * sin(0.84 * t)
	var kick := pow(0.5 + 0.5 * sin(cycle), 9.0) * (0.72 + 0.28 * sin(2.93 * t))
	var recoil := pow(0.5 + 0.5 * sin(cycle - 1.42), 13.0) * maxf(0.0, sin(2.93 * t - 0.92))
	var pulse := kick + 0.59 * recoil
	var effort := 0.06 + 0.72 * pulse if resting else 0.95 + 0.28 * sin(4.1 * clock)
	for i in SPINE.size():
		var wave := phase - 0.75 * i
		var flex: float = effort * BEND[i]
		var pitch := (0.32 + 0.21 * kick) * flex * sin(wave * 0.71)
		if resting:
			# The hands steady the belly; the free tail hangs, snaps and settles.
			flex *= smoothstep(-1.0, 2.6, i)
			pitch = smoothstep(0.75, 3.7, i) * (0.026 + 0.87 * flex * cos(wave - 0.43))
		_bend(SPINE[i], flex * sin(wave), pitch, 0.21 * flex * cos(wave))
	var gape := 0.5 + 0.5 * sin(breath)
	var flare := 0.5 + 0.5 * sin(breath - 1.18) + 0.28 * kick
	_bend(&"Jaw", 0.0, -gape * (0.028 + 0.023 * kick if resting else 0.139))
	_bend(&"GillL", 0.078 * flare)
	_bend(&"GillR", -0.078 * flare)
	var fan := 0.069 + 0.18 * effort
	var left := sin(beat * 0.43 + 0.76 * sin(t * 3.65))
	var right := sin(beat * 0.37 + 0.92 * cos(t * 2.84) + 2.35)
	_bend(&"PectoralL", fan * (0.93 + left), 0.11 * left - 0.19 * pulse, 0.08 * flare)
	_bend(&"PectoralR", -fan * (0.93 + right), 0.11 * right - 0.17 * recoil, -0.08 * flare)
	var fold := 0.68 + 0.07 * sin(breath * 0.7) if resting else 0.0
	_bend(&"PelvicL", fan * (0.6 + sin(phase * 0.56)) - fold * 0.48, 0.08 * right + 0.12 * kick - fold)
	_bend(&"PelvicR", -fan * (0.6 + cos(phase * 0.48)) + fold * 0.48, 0.09 * left - 0.1 * recoil - fold)
	_bend(&"Dorsal", 0.0, 0.06 * cos(breath) + 0.26 * kick + 0.09 * right, fan * sin(phase - 1.0))
	_bend(&"Soft", 0.0, 0.05 * sin(beat * 0.31) + 0.19 * recoil + 0.12 * left, fan * sin(phase - 2.4))
	_bend(&"Anal", 0.0, -0.06 * cos(breath - 1.8) - fold * 0.94, -fan * sin(phase - 2.9))
