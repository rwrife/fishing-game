extends RefCounted

const CENTER := Vector2(720, 405)
const FOCAL := 830.4
const HEIGHT := 1.6
const PITCH := -0.274


static func ray(point: Vector2, depth: float) -> Vector3:
	var delta := (point - CENTER) / FOCAL
	return Vector3(delta.x, -delta.y, -1) * depth


static func polar(angle: float, distance: float, height := 0.0) -> Vector3:
	return Vector3(sin(angle) * distance, height, -cos(angle) * distance)


static func surface(parent: Node, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


static func model(scene: PackedScene) -> Node3D:
	var instance: Node3D = scene.instantiate()
	for part: MeshInstance3D in instance.get_children():
		var mat := metal(Color.WHITE)
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		match str(part.name):
			"metal":
				mat.metallic = 0.79
				mat.roughness = 0.26
			"paint":
				mat.metallic = 0.32
				mat.roughness = 0.21
				mat.clearcoat_enabled = true
			"chart", "sonar":
				mat.albedo_texture = load("res://art/%s.webp" % part.name)
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			"cloth", "carpet":
				mat.roughness = 0.94
				mat.albedo_texture = preload("res://art/fabric.webp")
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3.ONE * (4.5 if part.name == &"cloth" else 1.8)
				mat.albedo_color = Color(1.35, 1.35, 1.35)
		part.material_override = mat
	return instance


static func metal(color: Color, metallic := 0.0, roughness := 0.4) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func pbr(name: String, roughness := 0.84) -> StandardMaterial3D:
	var mat := metal(Color.WHITE, 0.0, roughness)
	mat.albedo_texture = load("res://art/%s.webp" % name)
	mat.normal_enabled = true
	mat.normal_texture = load("res://art/%s_normal.webp" % name)
	mat.vertex_color_use_as_albedo = true
	return mat


static func tube(parent: Node, mat: Material, sides := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1
	mesh.bottom_radius = 1
	mesh.height = 1
	mesh.radial_segments = sides
	mesh.rings = 1
	return surface(parent, mesh, mat)


static func span(mesh: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := b - a
	if axis.length_squared() < 0.000000001:
		mesh.visible = false
		return
	mesh.visible = true
	var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
	mesh.transform = Transform3D(basis.scaled_local(Vector3(radius, axis.length(), radius)), (a + b) * 0.5)
