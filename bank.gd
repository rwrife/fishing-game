extends Node3D

const Geo := preload("res://geometry.gd")
const STEPS := 400
const RINGS := 86
const REFLECTED := 2
const SHORE := [
	Vector2(-180, 11), Vector2(-112, 8.9), Vector2(-75, 9.6), Vector2(-48, 9.2),
	Vector2(-28, 14.8), Vector2(-18, 19), Vector2(-10, 33), Vector2(1, 63),
	Vector2(11, 42), Vector2(19, 21.2), Vector2(27, 15.8), Vector2(36, 18.4),
	Vector2(43, 32), Vector2(51, 77), Vector2(69, 131), Vector2(98, 108),
	Vector2(136, 85), Vector2(163, 29), Vector2(180, 11)
]

var rng := RandomNumberGenerator.new()
var coast := Curve.new()
var foliage := ShaderMaterial.new()
var batches := {}
var meshes := {}
var materials := {}


func _ready() -> void:
	rng.seed = 7731
	coast.min_domain = -180
	coast.max_domain = 180
	coast.max_value = 140
	for knot in SHORE:
		coast.add_point(knot)
	foliage.shader = preload("res://leaves.gdshader")
	foliage.set_shader_parameter("shoots", preload("res://art/shoots.webp"))
	materials["wood"] = Geo.pbr("bark_willow")
	materials["leaves"] = foliage
	var grass := Geo.metal(Color.WHITE, 0.0, 0.96)
	grass.vertex_color_use_as_albedo = true
	materials["rushes"] = grass
	for name: String in ["willow", "alder", "copse", "rushes", "thicket", "rock_moss_set_01", "rock_07", "fern_02",
			"shrub_02", "shrub_03", "dead_tree_trunk", "root_cluster_01"]:
		var scene: Node3D = load("res://art/%s.glb" % name).instantiate()
		if name not in ["willow", "alder", "copse", "rushes", "thicket"]:
			materials[name] = Geo.pbr(name)
		for part: MeshInstance3D in scene.get_children():
			var key := name + "/" + str(part.name)
			if name == "rushes": key = "rushes/rushes_0"
			meshes[key] = part.mesh
			batches[key] = []
		scene.free()
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://bed.gdshader")
	ground.set_shader_parameter("gravel", preload("res://art/ganges_river_pebbles.webp"))
	ground.set_shader_parameter("gravel_normal", preload("res://art/ganges_river_pebbles_normal.webp"))
	ground.set_shader_parameter("earth", preload("res://art/forest_ground_04.webp"))
	ground.set_shader_parameter("earth_normal", preload("res://art/forest_ground_04_normal.webp"))
	ground.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	Geo.surface(self, terrain(), ground).layers = REFLECTED
	grow_bank()
	for key: String in batches:
		var poses: Array = batches[key]
		if poses.is_empty(): continue
		var group := MultiMeshInstance3D.new()
		group.layers = REFLECTED
		var family := key.get_slice("/", 0)
		group.material_override = materials.get(family, materials.get(key.get_slice("/", 1)))
		group.multimesh = MultiMesh.new()
		group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		group.multimesh.mesh = meshes[key]
		group.multimesh.instance_count = poses.size()
		group.lod_bias = 0.39
		for i in poses.size():
			group.multimesh.set_instance_transform(i, poses[i])
		add_child(group)
	batches.clear()
	meshes.clear()


func shore(a: float) -> float:
	return coast.sample(a) + 0.48 * sin(a * 0.34) + 0.19 * cos(a * 0.97)


func ground_point(a: float, offset: float) -> Vector3:
	var p := Geo.polar(deg_to_rad(a), shore(a) + offset)
	var bumps := 0.22 * sin(p.x * 1.41) * sin(p.z * 1.17) + 0.11 * cos(3.2 * p.x + p.z)
	if offset < 0:
		var pool := smoothstep(-0.5, 10.0, p.x)
		var depth := 0.54 + 0.34 * smoothstep(4.0, 10.0, -p.z) + pool * 3.5
		p.y = (bumps * 0.43 - depth) * smoothstep(0, 4.7, -offset)
	else:
		p.y = 0.145 * minf(19, offset) + (bumps + 0.25 + 0.18 * sin(0.61 * p.x)) * smoothstep(0, 1.6, offset)
		p.y += smoothstep(9, 35, offset) * (1.2 * sin(a * 0.11) + sin(a * 0.51))
		p.y *= 1.0 - 0.63 * smoothstep(28, 64, shore(a))
	return p


func terrain() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var a := i * 360.0 / STEPS - 180
		for j in RINGS + 1:
			var offset := -shore(a) * pow(1 - j / 48.0, 1.65) if j < 48 else (j - 48) * 0.24
			if j > 78: offset += 0.55 * (j - 78) * (j - 78)
			var p := ground_point(a, offset)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
			if i < STEPS and j < RINGS:
				var index := i * (RINGS + 1) + j
				for k in [0, 1, RINGS + 1, 1, RINGS + 2, RINGS + 1]: st.add_index(index + k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func plant(name: String, p: Vector3, scale_factor: Vector3, turn: float, tilt := 0.0, variant := 0) -> void:
	var pose := Transform3D(Basis(Vector3.UP, turn).rotated(Vector3.FORWARD.rotated(Vector3.UP, turn), tilt).scaled_local(scale_factor), p)
	if name in ["willow", "alder", "copse", "thicket"]:
		batches[name + "/wood"].append(pose)
		batches[name + "/leaves"].append(pose)
	else:
		batches[name + "/" + name + "_" + str(variant)].append(pose)


func grow_bank() -> void:
	for i in 44:
		var a := rng.randf_range(-130, 46)
		var d := rng.randf_range(4.8, 16)
		var p := ground_point(a, d) - Vector3.UP * 0.26
		var scale_factor := rng.randf_range(0.44, 0.94)
		var species := "copse" if d > 9 else ("alder" if i % 2 else "willow")
		plant(species, p, Vector3.ONE * scale_factor, rng.randf() * TAU, rng.randf_range(-0.23, 0.23))
	for a in [-109, -81, -61, -41, -21, -17, 18, 25, 38]:
		plant("willow" if a % 3 else "alder", ground_point(a, 0.8), Vector3(0.79, 1.26, 0.79), rng.randf() * TAU, rng.randf_range(-0.31, 0.31))
	for i in 177:
		var a := rng.randf_range(-130, 46) if i < 53 else rng.randf_range(46, 161)
		var d := rng.randf_range(0.6, 18.0) if a > 46 else rng.randf_range(2.4, 6.4)
		var size := rng.randf_range(0.35, 0.83) if a < 46 else rng.randf_range(0.93, 3.16)
		plant("thicket", ground_point(a, d) - Vector3.UP * 0.14, Vector3.ONE * size, rng.randf() * TAU)
	for i in 94:
		var a := rng.randf_range(-120, 46)
		plant("rushes", ground_point(a, rng.randf_range(-0.3, 1.73)), Vector3.ONE * rng.randf_range(0.31, 1.18), rng.randf() * TAU)
	for i in 79:
		var a := rng.randf_range(-120, 45)
		var d := rng.randf_range(0.13, 3.4)
		var kind := ["fern_02", "shrub_03", "shrub_02"][i % 3] as String
		var size := rng.randf_range(0.94, 2.35)
		plant(kind, ground_point(a, d) - Vector3.UP * 0.068, Vector3.ONE * size, rng.randf() * TAU, 0, i % 4)
	for i in 68:
		var a := rng.randf_range(-122, 45)
		var p := ground_point(a, rng.randf_range(-1.4, 1.3))
		var size := rng.randf_range(0.08, 0.51)
		plant("rock_moss_set_01", p, Vector3(size, size * 0.81, size), rng.randf() * TAU, rng.randf_range(-0.38, 0.38), i % 6)
	for i in 65:
		var a := rng.randf_range(-124, 40)
		var p := ground_point(a, rng.randf_range(-6.0, 0.87))
		plant("rock_07", p, Vector3.ONE * rng.randf_range(0.23, 1.75), rng.randf() * TAU)
	plant("rock_moss_set_01", ground_point(-32, -2.4), Vector3(1.65, 0.94, 1.59), 0.42, -0.18, 1)
	plant("rock_moss_set_01", ground_point(-43, -1.3), Vector3(1.1, 0.66, 1.26), 1.17, 0.22, 4)
	plant("rock_moss_set_01", ground_point(24, -1.2), Vector3(1.6, 0.89, 1.1), -0.95, -0.23, 0)
	plant("root_cluster_01", ground_point(-70, 0.28) - Vector3.UP * 0.38, Vector3.ONE * 1.47, PI * 0.5)
	plant("root_cluster_01", ground_point(33, 0.24) - Vector3.UP * 0.65, Vector3.ONE * 0.89, -0.4)
	plant("dead_tree_trunk", ground_point(-74, -1.48) + Vector3.UP * 0.14, Vector3(2.4, 2.1, 2), 0.19, 0.158)
	plant("dead_tree_trunk", ground_point(-92, -0.2), Vector3(1.48, 1.28, 1.24), 1.24, 0.1)
	plant("dead_tree_trunk", ground_point(28, -0.2), Vector3.ONE * 1.6, 0.44, 0.04)
	for i in 72:
		var a := rng.randf_range(-31, 43) if i < 39 else rng.randf_range(45, 155)
		var d := rng.randf_range(9, 26)
		var size := rng.randf_range(0.65, 1.57)
		plant("copse", ground_point(a, d) - Vector3.UP * 0.36, Vector3(size, size * rng.randf_range(0.74, 1.4), size), rng.randf() * TAU)
	for i in 83:
		var a := rng.randf_range(-113, 45)
		var size := rng.randf_range(0.41, 1.26)
		plant("thicket", ground_point(a, rng.randf_range(0.48, 3.6)) - Vector3.UP * 0.32, Vector3(size, size * 0.76, size), rng.randf() * TAU, rng.randf_range(-0.48, 0.48))
	for i in 24:
		var a := rng.randf_range(-16, 16)
		plant("thicket", ground_point(a, rng.randf_range(0.2, 2.8)), Vector3.ONE * rng.randf_range(0.67, 1.73), rng.randf() * TAU)
	plant("root_cluster_01", ground_point(-43, 0.09) - Vector3.UP * 0.31, Vector3(1.17, 0.95, 0.92), 0.94, -0.14)
	plant("dead_tree_trunk", ground_point(-48, -0.7), Vector3(1.16, 1.33, 1.45), -0.46, 0.06)
	plant("rock_moss_set_01", ground_point(17, -3.9) + Vector3.UP * 0.46, Vector3(1.87, 1.08, 1.67), 0.81, 0.22, 3)
	plant("rock_moss_set_01", ground_point(20, -3.5) + Vector3.UP * 0.44, Vector3(1.39, 0.82, 1.26), -1.13, -0.08, 2)
