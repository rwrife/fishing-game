extends MultiMeshInstance3D

const Geo := preload("res://geometry.gd")
const SCHOOLS := [-1.23, -0.49, 0.28, 1.04]
const COUNT := 8
var scales := ShaderMaterial.new()


func _ready() -> void:
	var source := preload("res://art/shiner.glb").instantiate()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = source.get_node("Minnow").mesh
	source.free()
	multimesh.instance_count = SCHOOLS.size() * COUNT
	scales.shader = preload("res://minnows.gdshader")
	material_override = scales
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func swim(i: int, clock: float) -> Vector3:
	var school := i / COUNT
	var phase := 0.68 * clock + school * 3.6 + 0.18 * sin(i * 0.7 + 0.84 * clock)
	var angle: float = SCHOOLS[school] + 0.19 * sin(phase) + 0.052 * cos(i * 2.4) + 0.021 * (i % COUNT - 3.5)
	var distance := 3.43 + 0.21 * cos(phase) + 0.22 * sin(i * 2.4) + 0.06 * sin(i + clock * 2.3)
	return Geo.polar(angle, distance, -0.229 + 0.096 * sin(i * 4.27 + clock * 1.34) + 0.041 * sin(phase))


func animate(clock: float, hit: Vector3, age: float) -> void:
	scales.set_shader_parameter("clock", clock)
	var scatter := smoothstep(0.0, 0.27, age) * (1.0 - smoothstep(0.42, 2.4, age))
	for i in multimesh.instance_count:
		var point := swim(i, clock)
		var heading := swim(i, clock + 0.05) - point
		var away := point - hit
		var dart := (1.0 - smoothstep(0.15, 1.8, away.length())) * scatter
		away.y = 0
		away = away.normalized()
		point += away * dart * 0.31
		point.y = maxf(point.y - dart * 0.085, -0.08 - 0.5 * maxf(0, point.length() - 2.65))
		heading += away * dart * 0.042 * (1.0 - smoothstep(0.24, 0.61, age))
		var axis := Basis.looking_at(heading.normalized(), Vector3.UP) * Basis(Vector3.UP, PI / 2)
		axis = axis.rotated(axis.x, 0.32 * sin(3.24 * clock + i * 2.23))
		var length := 0.086 + 0.026 * sin(i * 3.72)
		multimesh.set_instance_transform(i, Transform3D(axis.scaled(Vector3.ONE * length), point))
