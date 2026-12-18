extends Node3D

const Geo := preload("res://geometry.gd")

var hook := Vector3.ZERO
var wire := Geo.metal(Color("c2c5bb"), 0.54, 0.19)


# Dimensions are millimetres, with the line tie at the origin.
func _init(kind: int) -> void:
	var brass := Geo.metal(Color("dc9735"), 0.43, 0.18)
	var red := Geo.metal(Color("af3b13"), 0.2, 0.26)
	var black := Geo.metal(Color("151511"), 0.1, 0.15)
	match kind:
		0:
			oval(Vector3(-6, 0, 0), Vector3(7, 6, 6), red)
			for i in 8:
				oval(Vector3(-10 - i * 3, 0, 0), Vector3(2.4, 4, 4), red if i % 2 == 0 else black)
			for side in [-1, 1]:
				oval(Vector3(-38, 5 * side, 0), Vector3(11, 3.8, 2), red).rotation.z = -side * 0.42
			hook = Vector3(-31, -6, 0)
		1:
			var enamel := Geo.metal(Color("426764"), 0.32, 0.19)
			oval(Vector3(-23, 0, 0), Vector3(23, 6, 5), wire)
			oval(Vector3(-23, 3, 0), Vector3(22, 4.2, 4.3), enamel)
			oval(Vector3(-5, -4, 0), Vector3(8, 1, 4), wire).rotation.z = -0.55
			treble(Vector3(-43, -12, 0))
			hook = Vector3(-16, -16, 0)
		2:
			link(Vector3.ZERO, Vector3(-12, -9, 0))
			link(Vector3.ZERO, Vector3(-36, 9, 0))
			oval(Vector3(-12, -9, 0), Vector3(7, 4.2, 4.2), brass)
			oval(Vector3(-34, 6, 0), Vector3(11, 4.8, 1.6), brass).rotation.z = 0.45
			hook = Vector3(-32, -14, 0)
	if kind != 1:
		var head := Vector3(-6, 0, 0) if kind == 0 else Vector3(-12, -9, 0)
		for i in 11:
			var skirt := Vector3(-31 - 5 * sin(i * 3.5), 8 * cos(i * 2.4), 7 * sin(i * 2.4))
			link(head, head + skirt, brass if i % 3 == 0 else red)
		link(head, hook + Vector3.UP * 5)
	for side in [-1, 1]:
		var eye := Vector3(-11, -9, side * 4) if kind == 2 else Vector3(-8, 1, side * 4.2)
		oval(eye, Vector3(2.4, 2.4, 1.7), brass)
		oval(eye + Vector3.BACK * side, Vector3(1.45, 1.45, 1.1), black)
	treble(hook)


func oval(center: Vector3, radii: Vector3, material: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 16
	sphere.rings = 8
	var part := Geo.surface(self, sphere, material)
	part.position = center
	part.scale = radii * 2
	return part


func link(a: Vector3, b: Vector3, material: Material = wire) -> void:
	Geo.span(Geo.tube(self, material, 6), a, b, 0.55)


func treble(base: Vector3) -> void:
	link(base, base + Vector3.UP * 12)
	for i in 3:
		var side := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		var bend := base + side * 3 + Vector3.UP
		link(base, bend)
		link(bend, base + side * 4 + Vector3.UP * 5)
