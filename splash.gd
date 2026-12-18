extends MultiMeshInstance3D

const LIFETIME := 0.98

var material := ShaderMaterial.new()
var start := -LIFETIME


func _init() -> void:
	material.shader = preload("res://splash.gdshader")
	material.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	# Draw after the refractive water, which samples the opaque scene.
	material.render_priority = 2
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3, -0.1, -3), Vector3(6, 1.8, 6))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var patch := QuadMesh.new()
	patch.subdivide_width = 3
	patch.subdivide_depth = 1
	multimesh.mesh = patch
	multimesh.instance_count = 224
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	visible = false


func burst(clock: float, point: Vector3, power: float, lateral: Vector3) -> void:
	start = clock
	position = point
	material.set_shader_parameter("power", power)
	material.set_shader_parameter("spin", fposmod(clock * 7.61, TAU))
	material.set_shader_parameter("lateral", lateral)
	multimesh.visible_instance_count = mini(multimesh.instance_count, 48 + roundi(power * 146))
	visible = true


func animate(clock: float, tint: Color) -> void:
	if not visible: return
	visible = clock - start < LIFETIME
	material.set_shader_parameter("age", clock - start)
	material.set_shader_parameter("light", Vector3(tint.r, tint.g, tint.b))
