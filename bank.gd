extends Node3D

const Geo := preload("res://geometry.gd")
const STEPS := 384
const RINGS := 54
const REFLECTED := 2
const SHORE: Array[Vector2] = [
	Vector2(-180, 8), Vector2(-145, 8.4), Vector2(-128, 10.7), Vector2(-115, 15),
	Vector2(-110, 26), Vector2(-108, 50), Vector2(-104, 49), Vector2(-100, 43),
	Vector2(-95, 38), Vector2(-90, 34), Vector2(-86, 29), Vector2(-79, 25),
	Vector2(-72, 20), Vector2(-63, 14.8), Vector2(-53, 12.6),
	Vector2(-41, 13.9), Vector2(-32, 16.8), Vector2(-21, 19.9), Vector2(-11, 34),
	Vector2(-2, 39), Vector2(12, 24.3), Vector2(24, 19.5), Vector2(36, 24.2),
	Vector2(43, 33), Vector2(51, 77), Vector2(68, 126), Vector2(88, 116),
	Vector2(103, 83), Vector2(114, 92), Vector2(136, 67), Vector2(163, 16), Vector2(180, 8)
]

const FLOW_ORIGIN := Vector2(128, 160)
const FLOW_SIZE := 256

var rng := RandomNumberGenerator.new()
var coast := Curve.new()
var foliage := ShaderMaterial.new()
var canopy := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var batches := {}
var meshes := {}
var materials := {}
var wakes := Image.create_empty(FLOW_SIZE, FLOW_SIZE * 2, false, Image.FORMAT_RGBA8)


func _ready() -> void:
	coast.min_domain = -180
	coast.max_domain = 180
	coast.max_value = 140
	for knot in SHORE:
		coast.add_point(knot)
	for i in range(1, SHORE.size() - 1):
		var slope := (SHORE[i + 1].y - SHORE[i - 1].y) / (SHORE[i + 1].x - SHORE[i - 1].x)
		coast.set_point_left_tangent(i, slope)
		coast.set_point_right_tangent(i, slope)
	foliage.shader = preload("res://leaves.gdshader")
	foliage.set_shader_parameter("shoots", preload("res://art/boughs.png"))
	materials["crown"] = foliage
	materials["wood"] = natural_surface("bark_willow")
	materials["snag"] = materials.wood.duplicate()
	materials.snag.set_shader_parameter("bleached", true)
	var grass := Geo.metal(Color.WHITE, 0.0, 0.96)
	grass.vertex_color_use_as_albedo = true
	grass.metallic_specular = 0.0
	grass.albedo_color = Color("b7c096")
	materials["rushes"] = grass
	for family: String in ["floodplain", "rushes", "rock_moss_set_01", "rock_07", "fern_02",
			"shrub_02", "shrub_03", "dead_tree_trunk", "root_cluster_01"]:
		var scene: Node3D = load("res://art/%s.glb" % family).instantiate()
		if family not in ["floodplain", "rushes"]:
			materials[family] = natural_surface(family)
		for part: MeshInstance3D in scene.get_children():
			var key := str(part.name) if family != "rushes" else "rushes_0"
			meshes[key] = part.mesh
			batches[key] = []
		scene.free()
	ground.shader = preload("res://bed.gdshader")
	ground.set_shader_parameter("gravel", preload("res://art/ganges_river_pebbles.webp"))
	ground.set_shader_parameter("gravel_normal", preload("res://art/ganges_river_pebbles_normal.webp"))
	ground.set_shader_parameter("earth", preload("res://art/forest_ground_04.webp"))
	ground.set_shader_parameter("earth_normal", preload("res://art/forest_ground_04_normal.webp"))
	ground.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	ground.set_shader_parameter("waves", preload("res://art/wavelets.png"))
	Geo.surface(self, terrain(), ground).layers = REFLECTED
	rng.seed = 3021
	woodland()
	rng.seed = 7731
	grow_bank()
	shoals()
	for key: String in batches:
		var poses: Array = batches[key]
		if poses.is_empty(): continue
		var group := MultiMeshInstance3D.new()
		group.layers = REFLECTED
		var family := key.rsplit("_", true, 1)[0]
		if key.ends_with("_wood"): family = "wood"
		if key.ends_with("_crown"): family = "crown"
		group.material_override = materials[family]
		group.multimesh = MultiMesh.new()
		group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		group.multimesh.mesh = meshes[key]
		group.multimesh.instance_count = poses.size()
		group.lod_bias = 0.34
		for i in poses.size():
			group.multimesh.set_instance_transform(i, poses[i])
		add_child(group)
	batches.clear()
	meshes.clear()


func natural_surface(family: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://bank.gdshader")
	mat.set_shader_parameter("diffuse", load("res://art/%s.webp" % family))
	mat.set_shader_parameter("relief", load("res://art/%s_normal.webp" % family))
	mat.set_shader_parameter("growth", preload("res://art/surface.png"))
	mat.set_shader_parameter("vegetation", family.begins_with("fern") or family.begins_with("shrub"))
	return mat


func shore(a: float) -> float:
	return coast.sample(a) + 0.53 * sin(a * 0.34) + 0.21 * cos(a * 0.97) + 0.14 * sin(a * 1.73)


func ground_point(a: float, offset: float) -> Vector3:
	var edge := shore(a)
	var p := Geo.polar(deg_to_rad(a), edge + offset)
	var bumps := 0.19 * sin(p.x * 1.41) * sin(p.z * 1.17) + 0.092 * cos(3.2 * p.x + p.z)
	if offset < 0:
		var pool := smoothstep(1, 14, p.x + 0.25 * p.z)
		var channel := smoothstep(1.5, 9, -p.x) * (1.0 - smoothstep(4, 12, absf(p.z)))
		var depth := 0.48 + smoothstep(2, 7, p.length()) * 0.64 + pool * 3.7 + channel * 1.1
		var shelf := smoothstep(6, 13, -p.z) * (1.0 - smoothstep(16, 20, -p.z))
		depth = lerpf(depth, 0.55, shelf * (1.0 - smoothstep(5, 11, p.x)))
		p.y = (bumps - depth) * smoothstep(0, 5.2 + 1.3 * sin(a * 0.27), -offset)
	else:
		var cut := (1.0 - smoothstep(-55, -36, a)) * smoothstep(-84, -69, a)
		p.y = 0.128 * minf(23, offset) + (bumps + 0.21 + 0.19 * sin(0.61 * p.x)) * smoothstep(0, 1.7, offset)
		p.y += cut * smoothstep(0, 0.85, offset) * 0.87
		p.y += smoothstep(4, 39, offset) * (2.5 + 2.2 * sin(a * 0.11) + 1.2 * sin(a * 0.51))
		p.y *= 1.0 - 0.57 * smoothstep(26, 58, edge)
	# At grazing angles the radial offset is almost parallel to the upstream banks.
	var upstream := smoothstep(12, 19, -p.x)
	if upstream > 0:
		var margin := absf(p.z - meander(p.x)) - river_width(p.x)
		var bar := smoothstep(12, 22, -p.x) * (1.0 - smoothstep(22, 34, -p.x)) * smoothstep(1, 5, p.z)
		var section := minf(2.6, margin * (0.37 - 0.23 * bar)) + bumps * 0.56
		p.y = lerpf(p.y, section, upstream)
	return p


func meander(x: float) -> float:
	# Swing behind the near point, then turn back beyond the visible reach.
	var bend := 34.0 * smoothstep(21, 68, -x) - 16.0 * smoothstep(68, 100, -x)
	bend -= 2.7 * exp(-pow((x + 21.0) * 0.13, 2))
	return bend + 0.87 * sin(0.19 * x) + 0.36 * cos(0.35 * x)


func river_width(x: float) -> float:
	return 6.25 + 0.78 * sin(x * 0.23) + 1.28 * smoothstep(27, 44, -x) - 1.1 * exp(-pow((x + 27) * 0.26, 2))


func terrain() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var a := i * 360.0 / STEPS - 180
		var edge := shore(a)
		for j in RINGS + 1:
			# Keep the shallow foreground uniform even on rays that run up the entire river.
			var offset := (j - 30) * 0.25
			if j < 14:
				offset = j * 0.45 - edge
			elif j < 30:
				var t := (j - 14) / 16.0
				offset = (6.3 - edge) * (1.0 - t * t * (3.0 - 2.0 * t))
			elif j > 46:
				offset += 0.64 * (j - 46) * (j - 46)
			var p := ground_point(a, offset)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
			if i < STEPS and j < RINGS:
				var index := i * (RINGS + 1) + j
				for k in [0, 1, RINGS + 1, 1, RINGS + 2, RINGS + 1]: st.add_index(index + k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func grove(st: SurfaceTool, a: float, pos: Vector3, height: float, fir: bool) -> void:
	var cell := Vector2(rng.randi_range(0, 1) * 2 + (0 if fir else 1), rng.randi_range(0, 1))
	var right := Geo.polar(deg_to_rad(a + 90), height * rng.randf_range(0.67, 1.31))
	if pos.x < -20 and absf(pos.z - meander(pos.x)) < right.length() * 0.41 + river_width(pos.x) - 1.1: return
	var hue := Color("98b2a0") if fir else Color("d9d797").lerp(Color("94b987"), rng.randf())
	var light := rng.randf_range(0.59, 1.0)
	var lean := 0.12 * sin(0.31 * pos.x + 1.83 * pos.z)
	var flip := cos(pos.z * 3.4 - pos.x * 1.85) < 0.0
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		st.set_color(hue * light * (0.34 if corner.y > 0 else 1.0))
		st.set_normal(Vector3.UP)
		var uv := Vector2(1.0 - corner.x, corner.y) if flip else corner
		st.set_uv((cell + uv * 0.982 + Vector2.ONE * 0.009) * Vector2(0.25, 0.5))
		var x := corner.x - 0.5 + lean * (1.0 - corner.y)
		st.add_vertex(pos + x * right + Vector3.UP * height * (0.956 - corner.y))


func woodland() -> void:
	var trees := SurfaceTool.new()
	var hills := SurfaceTool.new()
	trees.begin(Mesh.PRIMITIVE_TRIANGLES)
	hills.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.021
	noise.fractal_octaves = 5
	for layer in 3:
		var radius := 151.0 + layer * 40.0
		for i in 511:
			var a := -151.0 + i * 0.59
			var h := 5 + layer * 6 + noise.get_noise_2d(a * 2.1, layer * 74) * (6 + layer * 4)
			h *= 0.61 + 0.42 * smoothstep(0, 72, absf(a))
			h *= 0.78 + 0.22 * smoothstep(3, 18, absf(a - 67))
			h = lerpf(-1, maxf(3.0, h), smoothstep(1.6, 13, absf(a + 90)))
			var top := Geo.polar(deg_to_rad(a), radius, h)
			var index := (layer * 511 + i) * 2
			var tint := Color("162d28").lerp(Color("536d81"), layer * 0.5)
			var shade := noise.get_noise_2d(a * 13, 35 * layer) * 0.36
			for y in [-2.0, h]:
				hills.set_color(tint * (0.63 + shade + y * 0.014))
				hills.set_normal(Vector3.UP)
				hills.add_vertex(Vector3(top.x, y, top.z))
			if i > 0:
				for k in [-2, -1, 0, -1, 1, 0]: hills.add_index(index + k)
			var height := rng.randf_range(3, 8.8) if layer < 2 else rng.randf_range(3.4, 6.5)
			height *= 0.94 + 0.34 * noise.get_noise_2d(a * 11, 278 + layer * 61)
			if absf(a + 90) > 3: grove(trees, a, top - Vector3.UP * 2.36, height, rng.randf() < 0.78)
			if a > 40 and a < 134:
				var crown := Geo.polar(deg_to_rad(a + 0.28), radius - 2.8, h - 2.0)
				var thickness := 1.0 + 0.38 * noise.get_noise_2d(a * 17, 422 + layer * 61)
				grove(trees, a, crown, 6.3 * thickness, i % 4 == 0)
				grove(trees, a, crown - Vector3.UP * 4, 7.5 * thickness, i % 5 == 0)
	for i in 710:
		var a := rng.randf_range(-148, 148)
		var d := rng.randf_range(5, 31)
		if shore(a) > 36 and i % 3 == 0: d = rng.randf_range(0.7, 5)
		var size := rng.randf_range(5.4, 15.6) * (0.91 + 0.26 * sin(a * 0.23))
		size *= 0.37 + 0.63 * smoothstep(4, 20, absf(a + 6))
		size *= 0.69 + 0.31 * smoothstep(5, 26, absf(a - 63))
		if absf(a + 90) > 21:
			grove(trees, a, ground_point(a, d) - Vector3.UP, size, rng.randf() < 0.43 + 0.32 * cos(a * 0.167))
	for i in 54:
		var a := rng.randf_range(-16, 10)
		var p := ground_point(a, rng.randf_range(8, 30))
		grove(trees, a, p - Vector3.UP * 0.5, rng.randf_range(3, 8.5), i % 4 == 0)
	for side in [-1, 1]:
		for i in 84:
			var x := rng.randf_range(-92, -22)
			var height := rng.randf_range(3.2, 11.5)
			height *= 0.43 + 0.57 * smoothstep(0, 15, absf(x + 40))
			var z: float = meander(x) + side * (river_width(x) + height * 0.45 + rng.randf_range(0, 7))
			var pos := Vector3(x, 0.14, z)
			grove(trees, rad_to_deg(atan2(x, -z)), pos, height, i % 3 == 0)
		for i in 56:
			var x := rng.randf_range(-64, -22)
			var z: float = meander(x) + side * (river_width(x) + rng.randf_range(0.55, 2.5))
			var y := (absf(z - meander(x)) - river_width(x)) * 0.37 - 0.37
			grove(trees, rad_to_deg(atan2(x, -z)), Vector3(x, y, z), rng.randf_range(1.4, 4.8), false)
	# Stagger smaller crowns in front of the high, distant tree line.
	for i in 182:
		var a := rng.randf_range(45, 143) if i < 150 else rng.randf_range(-13, 7)
		var size := rng.randf_range(1.8, 6.2) * (0.78 + 0.24 * sin(a * 0.65))
		var p := ground_point(a, rng.randf_range(1.0, 4.1))
		grove(trees, a, p - Vector3.UP * 0.28, size, i % 6 == 0)
	canopy = foliage.duplicate() as ShaderMaterial
	canopy.set_shader_parameter("shoots", preload("res://art/grove.png"))
	canopy.set_shader_parameter("backdrop", true)
	var ridge := Geo.metal(Color.WHITE)
	ridge.vertex_color_use_as_albedo = true
	ridge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ridge.vertex_color_is_srgb = true
	for mesh in [Geo.surface(self, hills.commit(), ridge), Geo.surface(self, trees.commit(), canopy)]:
		mesh.layers = REFLECTED
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func plant(key: String, p: Vector3, size: Vector3, turn: float, tilt := 0.0) -> void:
	var axis := Basis(Vector3.UP, turn) * Basis(Vector3.FORWARD, tilt)
	var pose := Transform3D(axis.scaled_local(size), p)
	if key in ["sycamore", "cedar", "sallow"]:
		batches[key + "_wood"].append(pose)
		batches[key + "_crown"].append(pose)
	else:
		batches[key].append(pose)


func grow_bank() -> void:
	for a in [-131, -118, -112, -110, -75, -69, -60, -55, -41, -34, -31, -25, -21, 14, 19, 22, 27, 31, 35, 43]:
		var d := rng.randf_range(0.56, 4.2)
		var kind := "sallow" if d < 1.65 else ("cedar" if rng.randf() < 0.45 else "sycamore")
		var size := rng.randf_range(0.61, 1.28)
		if a in [-112, -110]: size *= 0.41
		if a in [-41, -34, -31]: size *= 0.74
		if a in [-25, -21, 14]: size *= 0.78
		plant(kind, ground_point(a, d), Vector3(size, size * rng.randf_range(0.84, 1.24), size),
				rng.randf() * TAU, rng.randf_range(-0.23, 0.23))
	for i in 38:
		var a := rng.randf_range(-138, 45)
		if shore(a) > 33 or absf(a + 6) < 13: continue
		var kind := "sallow" if i % 3 else "sycamore"
		plant(kind, ground_point(a, rng.randf_range(1.4, 6.2)) - Vector3.UP * 0.34,
				Vector3.ONE * rng.randf_range(0.22, 0.52), rng.randf() * TAU, rng.randf_range(-0.38, 0.38))
	for i in 37:
		var a := rng.randf_range(-143, 47)
		var d := rng.randf_range(0.1, 2.8)
		for j in rng.randi_range(2, 5):
			var p := ground_point(a + rng.randf_range(-4, 4), d + rng.randf_range(-0.4, 0.8))
			var kind := ["fern_02", "shrub_03", "shrub_02"][rng.randi_range(0, 2)] as String
			if p.x < -20 and p.y < 0: continue
			plant(kind + "_" + str(i % 4), p - Vector3.UP * 0.075, Vector3.ONE * rng.randf_range(0.71, 1.8), rng.randf() * TAU)
	for a in [-133, -116, -76, -68, -59, -36, -10, -4, 8, 21, 27, 39, 43]:
		for i in rng.randi_range(4, 11):
			var p := ground_point(a + rng.randf_range(-4.4, 4.4), rng.randf_range(-0.73, 0.92))
			plant("rushes_0", p, Vector3.ONE * rng.randf_range(0.47, 1.13), rng.randf() * TAU)
	for a in [-122, -64, -56, -43, 33]:
		var size := rng.randf_range(0.78, 1.31)
		var tilt := sin(a * 1.45) * 0.22
		var p := ground_point(a, 0.16) - Vector3.UP * (0.41 + 0.14 * cos(a))
		plant("root_cluster_01_0", p, Vector3(size, size * 0.88, size), -deg_to_rad(a) + tilt * 1.7, tilt)
	plant("snag", ground_point(-60, 0.51), Vector3.ONE * 1.24, 0.78, 1.66)
	plant("snag", ground_point(-119, 0.4), Vector3.ONE * 0.91, 1.32, 0.28)
	plant("snag", ground_point(32, -0.43), Vector3.ONE * 0.65, 1.16, -1.54)
	plant("dead_tree_trunk_0", ground_point(-49, -1.75) + Vector3.UP * 0.49, Vector3(2.46, 1.65, 1.72), 0.48, 0.09)
	plant("dead_tree_trunk_0", ground_point(-114, -1.26) + Vector3.UP * 0.11, Vector3.ONE * 1.87, 1.26, 0.09)
	plant("dead_tree_trunk_0", ground_point(-28, -0.05), Vector3.ONE * 1.49, 0.49, -0.12)
	for a in [-122, -66, -54, -46, -38, 14, 29]:
		for i in 4:
			var p := ground_point(a + i, 0.52 + sin(i * 3.4) * 0.35)
			plant("fern_02_" + str(i), p - Vector3.UP * 0.09, Vector3.ONE * (1.5 + 0.49 * sin(a + i)), a + i)
	for x in [-22.5, -26.2, -29.0, -33.5, -39.5, -45.2, -49.5]:
		var z := meander(x) - river_width(x) - 0.87
		var size := 0.58 + 0.18 * sin(x * 0.72)
		var kind := "cedar" if x == -39.5 else ("sallow" if x < -27 else "sycamore")
		if x < -40: size *= 0.58
		plant(kind, Vector3(x, 0.16, z), Vector3.ONE * size, x * 0.4, 0.14)
		plant("rushes_0", Vector3(x, -0.04, z + 0.9), Vector3.ONE * 1.5, x)
		plant("shrub_02_2", Vector3(x + 0.82, 0.28, z - 1.8), Vector3.ONE * 2.4, x)
	for x in [-20.8, -23.5, -27.6]:
		var z := meander(x) + river_width(x)
		plant("sycamore", Vector3(x, 0.09, z + 1.75), Vector3.ONE * 0.56, x, 0.06)
		plant("rushes_0", Vector3(x, -0.03, z), Vector3.ONE * 1.13, x)
	plant("dead_tree_trunk_0", Vector3(-24.6, 0.04, 5.62), Vector3(1.79, 1.31, 1.15), -0.71, 0.12)
	for a in [-65, -59, -52, -45, -42, 31, 35]:
		var p := ground_point(a, -0.03)
		plant("rushes_0", p, Vector3(0.49, 0.61, 0.42), a)
		plant("fern_02_3", p, Vector3.ONE * 1.46, a * 0.81)


func shoals() -> void:
	for i in 68:
		var a := rng.randf_range(-140, 46)
		var p := ground_point(a, rng.randf_range(-1.4, 1.3))
		if p.x < -20: continue
		var size := rng.randf_range(0.13, 0.58)
		plant("rock_moss_set_01_" + str(i % 6), p, Vector3(size, size * 0.73, size), rng.randf() * TAU, rng.randf_range(-0.38, 0.38))
	for i in 92:
		var a := rng.randf_range(-135, 50)
		var d := rng.randf_range(-4.6, 0.87) if i < 62 else rng.randf_range(2.6, 6.3) - shore(a)
		var p := ground_point(a, d)
		if p.x < -36: continue
		plant("rock_07_0", p, Vector3.ONE * rng.randf_range(0.43, 2.42), rng.randf() * TAU)
	wakes.fill(Color(0.5, 0.5, 0, 0))
	# The same stones that break the surface drive the downstream flow field.
	for shelf: Vector3 in [Vector3(-118, 12.8, 1.13), Vector3(-75, 19, 1.02), Vector3(-39, 11.8, 0.82),
			Vector3(-23, 15.9, 1.3), Vector3(-5, 17.2, 0.64), Vector3(12, 16.3, 0.86),
			Vector3(21, 16.8, 1.35), Vector3(33, 20, 0.72), Vector3(44, 29, 1.75)]:
		var center := Geo.polar(deg_to_rad(shelf.x), shelf.y)
		for j in 5:
			var stone := center + Geo.polar(rng.randf() * TAU, j * 0.54)
			var size := shelf.z * (1.0 if not j else rng.randf_range(0.26, 0.71))
			stone.y = -size * rng.randf_range(0.12, 0.36)
			plant("rock_moss_set_01_" + str(rng.randi_range(0, 5)), stone, Vector3(size, size * 0.79, size), rng.randf() * TAU, rng.randf_range(-0.33, 0.33))
			obstacle(stone, size)
	obstacle(Vector3(-8.4, 0, -7.5), 0.67)
	obstacle(Vector3(-11, 0, 3.4), 0.64)
	for p in [Vector3(-6.8, -0.48, -5.6), Vector3(-3.6, -0.52, -10.2), Vector3(1.5, -0.51, -11.1)]:
		plant("rock_moss_set_01_1", p, Vector3(0.66, 0.52, 0.74), rng.randf() * TAU)
		obstacle(p, 0.51)
	for i in 24:
		var x := rng.randf_range(-56, -21)
		var side := -1 if i % 2 == 0 else 1
		var z := meander(x) + side * (river_width(x) + rng.randf_range(-1.2, 0.8))
		var y := minf(-0.08, (absf(z - meander(x)) - river_width(x)) * 0.29)
		plant("rock_moss_set_01_" + str(i % 6), Vector3(x, y, z),
				Vector3.ONE * rng.randf_range(0.3, 0.86), rng.randf() * TAU)
	for p in [Vector3(-26, -0.23, -1.2), Vector3(-21, -0.21, 4.1), Vector3(-16.7, -0.31, -3.4),
			Vector3(-12.6, -0.12, 2.6)]:
		var size := rng.randf_range(0.69, 1.07)
		plant("rock_moss_set_01_" + str(rng.randi_range(1, 4)), p, Vector3(size, size * 0.69, size), rng.randf() * TAU)
		obstacle(p, size)
	var boulder := Vector3(-10.9, -0.17, -3.12)
	plant("rock_moss_set_01_3", boulder, Vector3(1.36, 0.73, 1.0), 0.48, -0.22)
	obstacle(boulder, 1.18)


func obstacle(stone: Vector3, radius: float) -> void:
	# 4 texels per metre. RG deflects the current, B aerates the bow, A trails behind it.
	var center := Vector2(stone.x, stone.z) * 4 + FLOW_ORIGIN
	var extent := radius * 4
	var turn := lerpf(0.18, 0.5, smoothstep(18, 29, -stone.x))
	var asymmetry := 0.46 * sin(stone.z * 3.4 + stone.x)
	for y in range(maxi(0, floori(center.y - extent * 5)), mini(FLOW_SIZE, ceili(center.y + extent * 3))):
		for x in range(maxi(0, floori(center.x - extent * 3)), mini(FLOW_SIZE, ceili(center.x + extent * 8))):
			var q := ((Vector2(x, y) - center) / extent).rotated(turn)
			var spread := maxf(q.x, 0.0)
			var bend := exp(-q.length_squared() * 0.29)
			var wake := smoothstep(0.1, 1.5, q.x) * exp(-0.38 * spread - q.y * q.y / (0.68 + 0.24 * spread))
			var old := wakes.get_pixel(x, y)
			var bow := exp(-absf(q.length() - 1.03) * 2.4)
			wakes.set_pixel(x, y, Color(old.r - 0.33 * bend - 0.57 * wake, old.g + bend * q.y * 0.36,
					maxf(old.b, bow), maxf(old.a, wake)))
			if radius < 0.48: continue
			# Store the nearest eddy's local coordinates below the wake map. Paired
			# vortices draw foam upstream in the lee and release it on their outer edges.
			var side := 1.0 if q.y > 0.0 else -1.0
			var uv := (q - Vector2(2.56 + side * asymmetry, side * 0.91)) / Vector2(1.58, 0.88)
			var strength := 1.0 - smoothstep(0.52, 1.0, uv.length())
			strength *= 0.73 + side * asymmetry * 0.57
			if strength > wakes.get_pixel(x, y + FLOW_SIZE).a:
				wakes.set_pixel(x, y + FLOW_SIZE, Color(0.5 + uv.x * 0.5, 0.5 + uv.y * 0.5,
						0.5 + side * 0.5, strength))
