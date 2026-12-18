extends Node3D

const Geo := preload("res://geometry.gd")
const Lure := preload("res://lure.gd")
const Fishing := preload("res://fishing.gd")
const S := Fishing.State
const LURES := [preload("res://art/jig.svg"), preload("res://art/minnow.svg"), preload("res://art/spinner.svg")]
const GUIDES := [0.06, 0.14, 0.25, 0.36, 0.5, 0.65, 0.82, 1.0]
const JOINTS := 36

var game: Fishing
var clock := 0.0
var butt := Vector2(1035, 506)
var tip := Vector2(533, 165)
var windup := 0.0
var bend := 0.0
var crank := 0.18
var reach := 0.0
var reel_size := 1.1
var framing := 1.0
var rig := Node3D.new()
var rod: Array[MeshInstance3D] = []
var guides: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var line: Array[MeshInstance3D] = []
var lures: Array[Lure] = []
var reel := Geo.model(preload("res://art/baitcaster.glb"))
var handle := Geo.model(preload("res://art/crank.glb"))
var grip: Node3D = preload("res://art/grasp.glb").instantiate()
var hand: Node3D = preload("res://art/wind.glb").instantiate()
var pinch: Node3D = preload("res://art/pinch.glb").instantiate()
var support: Node3D = preload("res://art/support.glb").instantiate()
var fish: Node3D = preload("res://art/bass.glb").instantiate()
var skin: Array[ShaderMaterial] = []
var carbon := ShaderMaterial.new()
@onready var right: Skeleton3D = grip.get_node("Skeleton3D")
@onready var left: Skeleton3D = hand.get_node("Skeleton3D")


func _ready() -> void:
	add_child(rig)
	rig.add_child(reel)
	reel.add_child(grip)
	reel.add_child(handle)
	handle.position = Vector3(-0.052, 0.029, 0)
	rig.add_child(hand)
	add_child(pinch)
	add_child(support)
	var angler := ShaderMaterial.new()
	angler.shader = preload("res://angler.gdshader")
	angler.set_shader_parameter("skin_color", preload("res://art/angler.webp"))
	angler.set_shader_parameter("skin_normal", preload("res://art/angler_normal.webp"))
	angler.set_shader_parameter("skin_surface", preload("res://art/angler_surface.webp"))
	for pose: Node3D in [grip, hand, pinch, support]:
		var mesh: MeshInstance3D = pose.get_node("Skeleton3D/skin")
		mesh.material_override = angler
		mesh.lod_bias = 8.0
	add_child(fish)
	for part: MeshInstance3D in fish.get_children():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scales.gdshader")
		mat.set_shader_parameter("skin", part.name == &"scales")
		mat.set_shader_parameter("eye", part.name == &"eye")
		mat.set_shader_parameter("membrane", part.name == &"fins")
		mat.set_shader_parameter("scales", preload("res://art/scales.webp"))
		mat.set_shader_parameter("bump", preload("res://art/scales_normal.webp"))
		part.material_override = mat
		skin.append(mat)
	for i in LURES.size():
		var lure := Lure.new(i)
		rig.add_child(lure)
		lures.append(lure)
	carbon.shader = preload("res://graphite.gdshader")
	for i in JOINTS:
		rod.append(Geo.tube(rig, carbon))
	for p in GUIDES:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.78
		ring.outer_radius = 1.12
		ring.rings = 20
		ring.ring_segments = 8
		guides.append(Geo.surface(rig, ring, carbon))
		feet.append(Geo.tube(rig, carbon, 6))
	var braid := Geo.metal(Color("d7e781"))
	var leader := Geo.metal(Color("dadeca"))
	for i in GUIDES.size() + 10:
		line.append(Geo.tube(rig, braid if i < GUIDES.size() else leader, 6))


# Rotate about the line tie or the fish's lip, not the object's center.
func place(mesh: Node3D, point: Vector3, anchor: Vector3, angle: float, size: float, turn := 0.0) -> void:
	var axis := Basis(Vector3.BACK, -angle) * Basis(Vector3.UP, turn)
	axis = axis.scaled(Vector3.ONE * size)
	mesh.transform = Transform3D(axis, point - axis * anchor)


func animate(river, dt: float, winding: bool) -> void:
	game = river.game
	clock = river.clock
	framing = minf(1, 810.0 / river.hud.height)
	var t := game.age
	var state := game.state
	var tint := Vector3(river.tint.r, river.tint.g, river.tint.b)
	for mat in skin:
		mat.set_shader_parameter("clock", clock)
		mat.set_shader_parameter("species", game.species)
		mat.set_shader_parameter("resting", state == S.SHOW)
	carbon.set_shader_parameter("tint", tint)
	carbon.set_shader_parameter("clock", clock)
	var presenting := state == S.SHOW or (state == S.LAND and t >= 1.34)
	rig.visible = state != S.SHOW and (state != S.LAND or t < 1.47)
	pinch.visible = presenting
	support.visible = presenting
	fish.visible = presenting
	if presenting:
		present(t + 0.31 if state == S.SHOW else t - 1.34)
	if not rig.visible: return
	var breathe := Vector2(13.0 * sin(clock * 1.7), 9.0 * cos(clock * 1.9))
	var wrist := Vector2(1075, 761) + breathe
	var target := Vector2(684, 259) + breathe * 1.52
	var scale_to := 1.03
	var strain := 0.0
	var water: Vector3 = to_local(river.water_point)
	var style := game.cast_style
	var phase: float = t / Fishing.CAST_TIME[style] if state == S.CAST else 0.0
	var flick := 0.0
	if winding:
		crank += dt * (11.0 - game.tension * 2.0)
		wrist += Vector2(9 * sin(crank), 6 * cos(crank))
	reach = move_toward(reach, 1.0 if winding else 0.0, dt * 4.8)
	windup = move_toward(windup, 1.0 if state == S.LOAD else 0.0, dt * 6.0)
	if windup > 0:
		wrist += Vector2(92, -301) * windup
		target += [Vector2(598, -555), Vector2(934, -398), Vector2(1149, 23)][style] * windup
		scale_to += 0.21 * windup
	match state:
		S.CAST:
			flick = smoothstep(0.0, 0.43, phase) * (1.0 - smoothstep(0.43, 1.0, phase))
			var shift: Vector2 = [Vector2(-41, 28), Vector2(20, -48), Vector2(-128, 67)][style]
			wrist = wrist.lerp(Vector2(866, 501) + shift, flick)
			target = target.lerp(Vector2(596, 155) + shift * 1.4, flick)
			target.y += 77 * sin(phase * PI * 3) * (1.0 - phase)
			scale_to = lerpf(scale_to, 0.94, flick)
		S.DRIFT, S.BITE:
			wrist += Vector2(-40, -15)
			target += Vector2(clampf(game.cast_yaw - game.yaw, -23, 23) * 5, 37 + sin(4.2 * clock) * 11)
			scale_to = 1.06
			if state == S.BITE:
				target += Vector2(42, 73 + 37 * sin(31 * t))
				strain = 0.57
		S.FIGHT:
			var tug := game.run * 28.0 * sin(22 * clock)
			var hook := 232.0 * exp(-t * 5.0)
			var side: float = river.steering * 172.0
			wrist += Vector2(-122 + side * 0.45, -47 - hook + tug * 0.27)
			target = Vector2(486 + side + 34 * sin(clock * 3.2), 183 + 74 * game.tension + tug - hook * 1.8)
			strain = 0.17 + game.tension * 0.69 + 0.18 * game.run
			scale_to = 1.09 + hook * 0.0014
		S.LAND:
			var lift := smoothstep(0, 0.77, t)
			wrist += Vector2(264, -322) * lift
			target += Vector2(198, -622) * lift
			strain = 0.78 * (1 - lift)
			wrist += Vector2(823, 290) * smoothstep(1.03, 1.6, t)
	if state in [S.DRIFT, S.FIGHT]:
		wrist += Vector2(-34, -104) * reach
		target += Vector2(171, -39) * reach
	wrist.x = lerpf(720, wrist.x, framing)
	target.x = lerpf(720, target.x, framing)
	var response := 1 - exp(-dt * (25.0 if state in [S.CAST, S.LAND] else 12.0))
	butt = butt.lerp(wrist, response)
	tip = tip.lerp(target, response)
	bend = lerpf(bend, strain, response)
	reel_size = lerpf(reel_size, scale_to, response)
	var root := Geo.ray(butt, 0.56 / reel_size)
	var end := Geo.ray(tip, 2.31 - windup * 1.36)
	if state == S.FIGHT:
		end = end.lerp(water, 0.045 * bend / maxf(1.0, game.distance * 0.25))
	var anchor := animate_reel(root, end, flick)
	var contact := animate_bait(end, water, phase, river.last_burst)
	animate_rod(root, end, anchor, contact)


func animate_bait(end: Vector3, water: Vector3, phase: float, burst: float) -> Vector3:
	var state := game.state
	var t := game.age
	var hang := end + Vector3(0.062 * sin(clock * 3.1) - 0.15 * windup, -0.43, 0.22)
	var contact := hang
	var show_lure := state in [S.READY, S.LOAD, S.CAST, S.LOST, S.LAND]
	if state == S.CAST:
		var flight := smoothstep(0.08, 1, phase)
		contact = hang.lerp(water, flight)
		contact.y += sin(flight * PI) * [0.83, 1.52, 0.53][game.cast_style]
		contact.x += sin(flight * PI) * [0.32, -0.18, -0.71][game.cast_style]
	elif state in [S.DRIFT, S.BITE, S.FIGHT]:
		contact = water
		if state == S.FIGHT and game.run > 0 and burst < 0.44:
			var p := burst / 0.44
			var jump := sin(p * PI)
			contact.y += jump * game.length_cm * 0.0065
			contact.x += 0.068 * jump * game.surge_side
			fish.visible = true
			var roll := -1.05 + sin(t * 12) * 0.33 + 0.51 * p
			place(fish, contact, Vector3.RIGHT, roll, game.length_cm * 0.01, 0.36 * sin(t * 6))
	elif state == S.LAND and not pinch.visible:
		var lift := smoothstep(0, 0.86, t)
		var landing := Vector2(427 + sin(t * 5.8) * 84, 207 + cos(t * 8.0) * 48)
		if game.landing_style == 1:
			landing = Vector2(520 + sin(t * 7.5) * 120, 268 + sin(t * 5) * 75)
		landing.x = lerpf(720, landing.x, framing)
		landing.y += smoothstep(1.03, 1.5, t) * 750
		contact = water.lerp(Geo.ray(landing, 0.74), lift)
		fish.visible = true
	for i in lures.size():
		lures[i].visible = i == game.bait and show_lure
		if lures[i].visible:
			place(lures[i], contact, Vector3.ZERO, -1.08 + sin(clock * 3.1) * 0.22, 0.001, 0.49 * sin(clock * 2.8))
			if state == S.LAND and not pinch.visible:
				var lip := lures[i].transform * lures[i].hook
				place(fish, lip, Vector3.RIGHT, -PI / 2 + 0.31 * sin(clock * 14), game.length_cm * 0.01, 0.59 * sin(clock * 7.2))
	return contact


func shaft(root: Vector3, end: Vector3, p: float) -> Vector3:
	return root.lerp(end, p) + Vector3(-0.22, 0.61, 0.09) * (0.02 + bend) * p * (1.0 - p)


func animate_rod(root: Vector3, end: Vector3, spool: Vector3, contact: Vector3) -> void:
	var prev := root
	for i in JOINTS:
		var t := (i + 1.0) / JOINTS
		var pos := shaft(root, end, t)
		Geo.span(rod[i], prev, pos, lerpf(0.0056, 0.0017, t))
		prev = pos
	prev = spool
	for i in GUIDES.size():
		var p: float = GUIDES[i]
		var pos := shaft(root, end, p)
		var tangent := (pos - shaft(root, end, p - 0.01)).normalized()
		var normal := tangent.cross(Vector3.LEFT).normalized()
		var r := lerpf(0.0094, 0.004, p)
		var eye := pos + normal * r * 2.2
		guides[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, tangent)).scaled(Vector3.ONE * r), eye)
		Geo.span(feet[i], pos, eye, 0.0015)
		Geo.span(line[i], prev, eye, 0.00062)
		prev = eye
	var leader := prev
	for i in 10:
		var t := (i + 1) * 0.1
		var sag := 0.21 if game.state == S.CAST else 0.029
		if game.state == S.FIGHT: sag = 0.013 * (1.0 - game.tension)
		var next := leader.lerp(contact, t) + Vector3.DOWN * sin(t * PI) * sag
		Geo.span(line[GUIDES.size() + i], prev, next, maxf(0.00053, -prev.z * 0.00043))
		prev = next


func animate_reel(root: Vector3, end: Vector3, flick: float) -> Vector3:
	var axis := Basis.looking_at((shaft(root, end, 0.04) - root).normalized(), Vector3.UP)
	var roll := 0.17 + 0.075 * sin(clock * 1.7) - 0.56 * windup - 0.24 * flick
	var size := 1.03 * sqrt(framing)
	reel.transform = Transform3D((axis * Basis(Vector3.BACK, roll)).scaled(Vector3.ONE * size), root)
	aim_arm(right, reel, Vector3(0.67, -0.64 - 0.19 * flick, 0.77), -roll * 0.55)
	right.set_bone_pose_rotation(right.find_bone("Thumb2"), Quaternion(Vector3.RIGHT, 0.32 * flick))
	handle.rotation.x = crank
	hand.visible = reach > 0.0
	if hand.visible:
		var point := reel.transform * handle.transform * Vector3(-0.029, 0.049, 0)
		point += Vector3(-0.49, -0.29, 0.06) * (1 - reach)
		place(hand, point, Vector3.ZERO, 0.08 * sin(crank) - roll, size, -0.07)
		aim_arm(left, hand, Vector3(-0.68, -0.71, 0.66), 0.17 * cos(crank))
		left.set_bone_pose_rotation(left.find_bone("Index1"), Quaternion(Vector3.BACK, 0.37 * (1.0 - reach)))
		left.set_bone_pose_rotation(left.find_bone("Thumb1"), Quaternion(Vector3.BACK, -0.36 * (1.0 - reach)))
	return reel.transform * Vector3(0, 0.039, -0.033)


func aim_arm(bones: Skeleton3D, parent: Node3D, direction: Vector3, roll: float) -> void:
	# Solve back from the fixed grip so cranking never pulls the fingers off the knob.
	var forearm := bones.find_bone("Forearm")
	var twist := bones.find_bone("Twist")
	var rest := bones.get_bone_rest(twist).origin.normalized()
	var goal := (parent.basis.inverse() * direction).normalized()
	var rotation := Quaternion(rest, goal)
	var limit := deg_to_rad(38.0)
	if rotation.get_angle() > limit:
		rotation = Quaternion(rotation.get_axis(), limit)
	bones.set_bone_pose_rotation(forearm, rotation)
	bones.set_bone_pose_rotation(twist, Quaternion(rest, roll))


func present(t: float) -> void:
	var pose := game.landing_style
	var up := 1.0 - smoothstep(0.0, 0.56, t)
	var center := Vector2(715, 321) if pose == 0 else Vector2(722, 339)
	center += Vector2(7 * sin(clock * 2.4), up * 771 + sin(clock * 3.0) * 8)
	var angle := sin(clock * 1.9) * 0.045 - 0.14 * up - (0.23 if pose == 0 else 0.04)
	var size := game.length_cm * 0.01
	var depth := (0.29 + 0.79 * size) / minf(1.0, framing * 1.59)
	place(fish, Geo.ray(center, depth), Vector3(0.5, 0, 0), angle, size, 0.16 * sin(clock * 1.64))
	place(pinch, fish.transform * Vector3(0.97, -0.017, 0), Vector3.ZERO, -angle * 0.28, 1, 0.04)
	place(support, fish.transform * Vector3(0.4, -0.087, 0), Vector3.ZERO, angle, 1, -0.14)
