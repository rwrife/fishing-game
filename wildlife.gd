extends Node3D

const Geo := preload("res://geometry.gd")
const Bank := preload("res://bank.gd")
const Fish := preload("res://fish.gd")
const Splash := preload("res://splash.gd")
var darters := MultiMeshInstance3D.new()
var swallows := MultiMeshInstance3D.new()
var skaters := MultiMeshInstance3D.new()
var ripples := PackedVector3Array()
var hunter: Fish
var spray := Splash.new()
var next_rise := randf_range(20, 54)
var rise_at := -20.0
var target := Vector3.ZERO
var course := Basis.IDENTITY
var impacts := 0


func _ready() -> void:
	var source := preload("res://art/wildlife.glb").instantiate()
	skaters.multimesh = MultiMesh.new()
	skaters.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	skaters.multimesh.mesh = source.get_node("Skater").mesh
	skaters.multimesh.instance_count = 3
	skaters.material_override = Geo.metal(Color("242220"))
	skaters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ripples.resize(skaters.multimesh.instance_count)
	add_child(skaters)
	add_child(spray)
	for flock: MultiMeshInstance3D in [darters, swallows]:
		var bird := flock == swallows
		var material := ShaderMaterial.new()
		material.shader = preload("res://wildlife.gdshader")
		material.render_priority = 1
		material.set_shader_parameter("bird", bird)
		flock.material_override = material
		flock.multimesh = MultiMesh.new()
		flock.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		flock.multimesh.mesh = source.get_node("Swallow" if bird else "Darter").mesh
		flock.multimesh.instance_count = 2 if bird else 8
		flock.layers = Bank.REFLECTED if bird else 1
		flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flock)
	source.free()


func hover(i: int, t: float) -> Vector3:
	var phase := t * (0.87 + 0.071 * i) + i * 4.37
	var dart := tanh(3.7 * sin(phase))
	var angle := -1.51 + i * 0.49 + 0.23 * dart + 0.09 * sin(phase * 0.69)
	var range_m := 3.1 + 0.8 * sin(i + phase * 0.71) + 0.13 * cos(phase * 1.94)
	return Geo.polar(angle, range_m, 0.44 + 0.23 * cos(phase) + 0.09 * sin(phase * 4.5))


func animate(river, lake: ShaderMaterial) -> void:
	var clock: float = river.clock
	var rain: float = river.weather.y
	for i in ripples.size():
		var phase := clock * (0.72 + 0.086 * i) + 3.3 * i
		var step := (floorf(phase) + smoothstep(0, 0.29, fposmod(phase, 1.0))) * PI / 4
		var p := Geo.polar(-0.98 + i * 0.97 + 0.086 * sin(step), 3.76 + 0.44 * cos(step), 0.006)
		skaters.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -step - i * 0.97), p))
		ripples[i] = Vector3(p.x, p.z, fposmod(phase, 1.0))
	lake.set_shader_parameter("skaters", ripples)
	darters.visible = rain < 0.79
	swallows.visible = rain < 0.66
	if darters.visible:
		darters.material_override.set_shader_parameter("clock", clock)
		for i in darters.multimesh.instance_count - 1:
			var p := hover(i, clock)
			var direction := hover(i, clock + 0.07) - p
			var axis := Basis.looking_at(direction.normalized(), Vector3.UP)
			var size := (0.77 + 0.17 * cos(i * 3.5)) * (1.0 - smoothstep(0.31, 0.79, rain))
			darters.multimesh.set_instance_transform(i, Transform3D(axis.scaled(Vector3.ONE * size), p))
	feed(river, lake)
	if swallows.visible:
		swallows.material_override.set_shader_parameter("clock", clock)
		var t := fposmod(clock + 1.2, 19.0)
		swallows.visible = t < 11.0
		for i in swallows.multimesh.instance_count:
			var x := (t - 3.2 - i * 0.46) * 8.4
			var h := 1.17 + i * 0.79 + 0.77 * sin(2.7 * t + i) + smoothstep(18, 46, x) * 11
			var p := Vector3(x, h, -8.6 + 2.3 * sin(t * 1.4 + i * 0.7))
			var flight := Vector3(8.4, 2.08 * cos(2.7 * t + i), 3.22 * cos(t * 1.4 + i * 0.7))
			var axis := Basis.looking_at(flight.normalized(), Vector3.UP) * Basis(Vector3.FORWARD, 0.63 * sin(t * 1.4 + i * 0.7))
			swallows.multimesh.set_instance_transform(i, Transform3D(axis, p))


func feed(river, lake: ShaderMaterial) -> void:
	var clock: float = river.clock
	if clock >= next_rise and river.game.yaw > 40 and river.weather.y < 0.45 and river.game.state in [river.S.READY, river.S.DRIFT]:
		var angle := deg_to_rad(clampf(river.game.yaw + randf_range(-15, 15), 49, 86))
		var p := Geo.polar(angle, randf_range(7.6, 10.8))
		next_rise = clock + randf_range(36, 87)
		if p.distance_to(river.water_point) > 2.8:
			if not hunter:
				hunter = Fish.new()
				add_child(hunter)
			rise_at = clock + 1.8
			target = p
			course = Basis(Vector3.UP, -angle)
			impacts = 0
	var t := clock - rise_at
	var prey := t >= -1.8 and t < 0.0
	var last := darters.multimesh.instance_count - 1
	darters.multimesh.visible_instance_count = last + int(prey)
	if prey:
		var fly := target + course * Vector3(-0.32 * t, 0.31 + 0.09 * sin(8 * t), -0.58 * t)
		darters.multimesh.set_instance_transform(last, Transform3D(course, fly))
	if not hunter: return
	hunter.visible = absf(t) < 0.45
	if hunter.visible:
		var height := 0.31 - 4.905 * t * t
		var nose := target + course * Vector3(t * 2.25, height, 0)
		var angle := atan2(-9.81 * t, 2.25)
		var axis := course * Basis(Vector3.BACK, angle)
		hunter.transform = Transform3D(axis.scaled(Vector3.ONE * 0.37), nose - axis.x * 0.37)
		hunter.animate(clock, false)
		if (impacts == 0 and t >= -0.25) or (impacts == 1 and t >= 0.25):
			impacts += 1
			spray.burst(clock, Vector3(nose.x, 0, nose.z), 0.57 if impacts == 1 else 0.89, course.x * 0.46)
			river.sounds.play("splash", -14, 1.23 if impacts == 1 else 1.04)
	spray.animate(clock, river.tint)
	lake.set_shader_parameter("rise", Vector3(spray.position.x, spray.position.z, clock - spray.start))
