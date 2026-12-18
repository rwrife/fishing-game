extends Node3D

const Geo := preload("res://geometry.gd")
const Bank := preload("res://bank.gd")
const Peninsula := preload("res://peninsula.gd")
const Fishing := preload("res://fishing.gd")
const Minnows := preload("res://minnows.gd")
const RAIN_COUNT := 520

var bank := Bank.new()
var minnows := Minnows.new()
var moss := ShaderMaterial.new()
var lake := ShaderMaterial.new()
var sky := ShaderMaterial.new()
var reflection := SubViewport.new()
var mirror := Camera3D.new()
var rain := MultiMeshInstance3D.new()
var bobber: MeshInstance3D
var environment := Environment.new()


func _ready() -> void:
	sky.shader = preload("res://sky.gdshader")
	sky.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("bccde2")
	environment.ambient_light_energy = 0.49
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	environment.fog_density = 0.004
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.92
	environment.tonemap_white = 2.7
	add_child(bank)
	add_child(Peninsula.new())
	add_child(minnows)
	var timber := preload("res://art/snags.glb").instantiate()
	add_child(timber)
	timber.rotation.y = -deg_to_rad(Fishing.SNAG_YAW)
	timber.position = Geo.polar(deg_to_rad(Fishing.SNAG_YAW), Fishing.SNAG_DISTANCE)
	var bark := ShaderMaterial.new()
	bark.shader = preload("res://snags.gdshader")
	bark.set_shader_parameter("bark", preload("res://art/bark_willow.webp"))
	bark.set_shader_parameter("bark_normal", preload("res://art/bark_willow_normal.webp"))
	bark.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	timber.get_node("Snags").material_override = bark
	timber.get_node("Snags").layers = Bank.REFLECTED
	moss.shader = preload("res://moss.gdshader")
	moss.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	timber.get_node("Moss").material_override = moss
	timber.get_node("Moss").layers = Bank.REFLECTED
	reflection.size = Vector2i(640, 360)
	reflection.world_3d = get_world_3d()
	reflection.handle_input_locally = false
	reflection.gui_disable_input = true
	add_child(reflection)
	mirror.cull_mask = Bank.REFLECTED
	mirror.environment = environment
	mirror.far = 248
	reflection.add_child(mirror)
	lake.shader = preload("res://creek.gdshader")
	lake.set_shader_parameter("reflection", reflection.get_texture())
	lake.set_shader_parameter("surface", preload("res://art/surface.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(290, 290)
	Geo.surface(self, plane, lake).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes(rain, RAIN_COUNT, Color(0.62, 0.73, 0.82, 0.48))
	bobber = Geo.surface(self, SphereMesh.new(), Geo.metal(Color("fc5729")))
	bobber.scale = Vector3(0.055, 0.095, 0.055)


func water_depth(angle: float, meters: float) -> float:
	return -bank.ground_point(angle, meters - bank.shore(angle)).y


func motes(node: MultiMeshInstance3D, count: int, color: Color) -> void:
	var material := Geo.metal(color)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bead := SphereMesh.new()
	bead.rings = 3
	bead.radial_segments = 6
	bead.material = material
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = bead
	node.multimesh.instance_count = count
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func animate(river, point: Vector3, hit: Vector3) -> void:
	var clock: float = river.clock
	var time: float = river.splash_time
	minnows.animate(clock, hit, time)
	moss.set_shader_parameter("clock", clock)
	var weather: Vector3 = river.weather
	var camera: Camera3D = river.camera
	var window := get_viewport().get_visible_rect().size
	reflection.size = Vector2i(roundi(360 * window.x / window.y), 360)
	mirror.fov = camera.fov
	mirror.position = camera.position * Vector3(1, -1, 1)
	mirror.rotation = camera.rotation * Vector3(-1, 1, -1)
	var sun: DirectionalLight3D = river.get_node("Sun")
	sun.rotation_degrees = Vector3(-54 + weather.z * 47, 46 + 40 * weather.z, 0)
	sun.light_energy = 1.43 - weather.y * 1.11 - weather.x * 0.72 - weather.z * 0.52
	environment.ambient_light_color = Color("bdcee1").lerp(Color("b8a2a3"), weather.z)
	environment.fog_light_color = Color("c2d9ea").lerp(Color("ffb875"), weather.z)
	environment.fog_density = 0.0008 + weather.x * 0.031 + weather.y * 0.014
	for mat in [lake, sky]:
		mat.set_shader_parameter("sun", sun.basis.z)
		mat.set_shader_parameter("weather", weather)
	bank.foliage.set_shader_parameter("wind", weather.y + weather.x * 0.19)
	var active: bool = river.game.state in [river.S.BITE, river.S.DRIFT, river.S.FIGHT]
	var fighting: bool = river.game.state == river.S.FIGHT
	lake.set_shader_parameter("clock", clock)
	lake.set_shader_parameter("strike", Vector2(hit.x, hit.z))
	lake.set_shader_parameter("splash_power", river.splash_power)
	lake.set_shader_parameter("bait", Vector2(point.x, point.z))
	lake.set_shader_parameter("impact", time)
	lake.set_shader_parameter("disturbance", 1.0 if fighting else (0.24 if active else 0.0))
	bobber.visible = river.game.state == river.S.DRIFT
	bobber.position = point + Vector3.UP * (0.018 + sin(clock * 6) * 0.012)
	rain.visible = weather.y > 0.02
	if rain.visible:
		rain.multimesh.visible_instance_count = roundi(RAIN_COUNT * weather.y)
		for i in rain.multimesh.visible_instance_count:
			var p := Geo.polar(i * 2.4, 1.2 + fposmod(i * 1.81, 7.9), fposmod(i * 2.8 - clock * 9.1, 6))
			p.x += 0.11 * p.y
			var axis := Basis(Vector3.BACK, -0.11).scaled_local(Vector3(0.007, 0.084, 0.007))
			rain.multimesh.set_instance_transform(i, Transform3D(axis, p))
