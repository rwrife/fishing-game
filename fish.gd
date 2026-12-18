extends Node3D

const SPECIES := ["largemouth", "smallmouth", "spotted", "perch", "bluegill", "trout", "crappie"]
const BEAT := [15.4, 17.8, 17.1, 19.6, 21.1, 18.8, 17.3]
const SPINE := [&"Spine1", &"Spine2", &"Spine3", &"Spine4", &"Peduncle", &"Tail", &"TailTip"]
const BEND := [0.038, 0.087, 0.145, 0.219, 0.263, 0.345, 0.284]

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
		model.free()
	# Only the displayed catch needs resident meshes and mip chains on the web.
	var path: String = "res://art/fish/" + SPECIES[index]
	model = load(path + ".glb").instantiate()
	add_child(model)
	bones = model.get_node("Fish/Skeleton3D")
	var mesh: MeshInstance3D = bones.get_node("Anatomy")
	var atlas := load(path + ".webp")
	var relief := load(path + "_normal.webp")
	for i in mesh.mesh.get_surface_count():
		var mat := ShaderMaterial.new()
		if mesh.mesh.surface_get_material(i).resource_name == &"Fins":
			mat.shader = preload("res://art/fish/fins.gdshader")
			# Keep translucent fins in front of the water's screen-space refraction pass.
			mat.render_priority = 1
		else:
			mat.shader = preload("res://art/fish/skin.gdshader")
		mat.set_shader_parameter("atlas", atlas)
		mat.set_shader_parameter("relief", relief)
		mesh.set_surface_override_material(i, mat)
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
	var phase := beat + 0.52 * sin(3.2 * clock)
	var breath := beat * 0.41
	var kick := pow(0.5 + 0.5 * sin(3.4 * clock + species), 6.0)
	var effort := 0.05 + 0.28 * kick if resting else 0.94 + 0.25 * sin(4.1 * clock)
	for i in SPINE.size():
		var wave := phase - 0.75 * i
		var flex: float = effort * BEND[i]
		var pitch := 0.24 * flex * sin(wave * 0.71) + (0.013 if resting and i >= 3 else 0.0)
		_bend(SPINE[i], flex * sin(wave), pitch, 0.13 * flex * cos(wave))
	var gape := 0.5 + 0.5 * sin(breath)
	var flare := 0.5 + 0.5 * sin(breath - 1.18)
	_bend(&"Jaw", 0.0, -gape * (0.033 if resting else 0.139))
	_bend(&"GillL", 0.078 * flare)
	_bend(&"GillR", -0.078 * flare)
	var fan := 0.054 + 0.16 * effort
	_bend(&"PectoralL", fan * (0.8 + sin(phase * 0.5)), 0.08 * sin(breath))
	_bend(&"PectoralR", -fan * (0.8 - sin(phase * 0.5)), -0.08 * sin(breath))
	_bend(&"PelvicL", fan * (0.45 + cos(phase * 0.5)))
	_bend(&"PelvicR", -fan * (0.45 - cos(phase * 0.5)))
	_bend(&"Dorsal", 0.0, 0.05 * cos(breath), fan * sin(phase - 1.0))
	_bend(&"Soft", 0.0, 0.04 * cos(breath), fan * sin(phase - 2.4))
	_bend(&"Anal", 0.0, -0.04 * cos(breath), -fan * sin(phase - 2.9))
