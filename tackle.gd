extends Node3D

const Geo := preload("res://geometry.gd")
const Lure := preload("res://lure.gd")
const Fish := preload("res://fish.gd")
const Fishing := preload("res://fishing.gd")
const S := Fishing.State
const LURES := [preload("res://art/jig.svg"), preload("res://art/minnow.svg"), preload("res://art/spinner.svg")]
const LEADER_STEPS := 16
const SUPPORTED := 1.34
const UNHOOKED := 1.56
const ROD_AWAY := 1.96

var game: Fishing
var clock := 0.0
var butt := Vector2(1030, 664)
var tip := Vector2(585, 203)
var windup := 0.0
var bend := Vector2.ZERO
var bend_speed := Vector2.ZERO
var crank := 0.18
var reach := 0.0
var reel_size := 1.1
var framing := 1.0
var rig := Node3D.new()
var rod: Node3D = preload("res://art/graphite.glb").instantiate()
var stations: Array[int] = []
var guides: Array[int] = []
var line := ImmediateMesh.new()
var filament := Geo.metal(Color.WHITE)
var lures: Array[Lure] = []
var reel := Geo.model(preload("res://art/baitcaster.glb"))
var handle := Geo.model(preload("res://art/crank.glb"))
var grip: Node3D = preload("res://art/grasp.glb").instantiate()
var hand: Node3D = preload("res://art/wind.glb").instantiate()
var pinch: Node3D = preload("res://art/pinch.glb").instantiate()
var support: Node3D = preload("res://art/support.glb").instantiate()
var cradle: Node3D = preload("res://art/support.glb").instantiate()
var fish := Fish.new()
var lifted := Transform3D.IDENTITY
var last_swim := Basis.IDENTITY
var lift_pull := Vector2.ZERO
var runoff := MultiMeshInstance3D.new()
var release_points := PackedVector3Array()
@onready var blank: Skeleton3D = rod.get_node("Skeleton3D")
@onready var spool: MeshInstance3D = reel.get_node("spool")
@onready var traveler: MeshInstance3D = reel.get_node("traveler")
@onready var right: Skeleton3D = grip.get_node("Skeleton3D")
@onready var left: Skeleton3D = hand.get_node("Skeleton3D")


func _ready() -> void:
	add_child(rig)
	rig.add_child(reel)
	reel.add_child(grip)
	reel.add_child(handle)
	reel.add_child(rod)
	handle.position = Vector3(-0.052, 0.029, 0)
	spool.position = Vector3(0, 0.032, 0.008)
	traveler.position = Vector3(0, 0.034, -0.036)
	for i in blank.get_bone_count():
		if blank.get_bone_name(i).begins_with("Eye"):
			guides.append(i)
		else:
			stations.append(i)
	var shaft: MeshInstance3D = blank.get_node("blank")
	shaft.lod_bias = 8.0
	for part: MeshInstance3D in [shaft, reel.get_node("cork"), spool, handle.get_node("rubber"),
			reel.get_node("paint"), reel.get_node("metal"), handle.get_node("metal")]:
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://graphite.gdshader")
		finish.set_shader_parameter("finish", ["blank", "cork", "spool", "rubber", "paint", "metal"].find(str(part.name)))
		part.material_override = finish
	filament.vertex_color_use_as_albedo = true
	filament.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	filament.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Composite over the creek's screen-reading water pass even on long casts.
	filament.render_priority = 1
	Geo.surface(rig, line, filament).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(hand)
	add_child(pinch)
	add_child(support)
	add_child(cradle)
	var angler := ShaderMaterial.new()
	angler.shader = preload("res://angler.gdshader")
	angler.set_shader_parameter("skin_color", preload("res://art/angler.webp"))
	angler.set_shader_parameter("skin_normal", preload("res://art/angler_normal.webp"))
	angler.set_shader_parameter("skin_surface", preload("res://art/angler_surface.webp"))
	angler.set_shader_parameter("twill", preload("res://art/fabric.webp"))
	angler.set_shader_parameter("mottling", preload("res://art/surface.png"))
	for pose: Node3D in [grip, hand, pinch, support, cradle]:
		var mesh: MeshInstance3D = pose.get_node("Skeleton3D/skin")
		mesh.material_override = angler
		mesh.lod_bias = 8.0
	add_child(fish)
	add_child(runoff)
	runoff.top_level = true
	runoff.global_transform = Transform3D.IDENTITY
	runoff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bead := SphereMesh.new()
	bead.rings = 3
	bead.radial_segments = 6
	var water := Geo.metal(Color(0.76, 0.88, 0.92, 0.56), 0.28, 0.1)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.render_priority = 2
	bead.material = water
	runoff.multimesh = MultiMesh.new()
	runoff.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	runoff.multimesh.mesh = bead
	runoff.multimesh.instance_count = 36
	release_points.resize(runoff.multimesh.instance_count)
	for i in LURES.size():
		var lure := Lure.new(i)
		rig.add_child(lure)
		lures.append(lure)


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
	filament.albedo_color = river.tint
	var presenting := state == S.SHOW or (state == S.LAND and t >= ROD_AWAY)
	runoff.visible = state == S.LAND and t < 1.85
	rig.visible = not presenting
	pinch.visible = presenting and game.species <= 2
	cradle.visible = presenting and not pinch.visible and game.length_cm >= 26
	support.visible = presenting or (state == S.LAND and t >= 0.97)
	fish.visible = state in [S.FIGHT, S.LAND, S.SHOW]
	if state == S.BITE or fish.visible:
		fish.set_species(game.species)
	if state == S.FIGHT:
		lifted = Transform3D.IDENTITY
		lift_pull = Vector2.ZERO
	if fish.visible:
		fish.animate(clock, presenting or (state == S.LAND and t >= SUPPORTED))
	if presenting:
		present(t + Fishing.LANDING_TIME - ROD_AWAY if state == S.SHOW else t - ROD_AWAY)
		return
	var breathe := Vector2(5.0 * sin(clock * 1.7), 6.0 * cos(clock * 1.9))
	var wrist := Vector2(1000, 633) + breathe
	var target := Vector2(585, 203) + breathe * 1.52
	var scale_to := 1.03
	var strain := 0.0
	var water: Vector3 = to_local(river.water_point)
	var style := game.cast_style
	var phase: float = t / Fishing.CAST_TIME[style] if state == S.CAST else 0.0
	var flick := 0.0
	var holding := winding or state in [S.BITE, S.FIGHT] or (reach > 0 and state == S.DRIFT)
	reach = move_toward(reach, 1.0 if holding else 0.0, dt * (5.5 if holding else 3.9))
	if winding and reach >= 1.0:
		crank -= dt * game.crank_speed()
		wrist += Vector2(5 * sin(crank), 4 * cos(crank))
	windup = move_toward(windup, 1.0 if state == S.LOAD else 0.0, dt * (3.7 if state == S.LOAD else 5.2))
	if windup > 0:
		var lift := smoothstep(0, 1, windup)
		wrist += Vector2(64, -214) * lift
		target += [Vector2(545, -690), Vector2(880, -520), Vector2(1280, -110)][style] * lift
		scale_to += 0.16 * lift
	match state:
		S.CAST:
			flick = smoothstep(0.0, 0.32, phase) * (1.0 - smoothstep(0.32, 1.0, phase))
			var shift: Vector2 = [Vector2(-41, 28), Vector2(20, -48), Vector2(-128, 67)][style]
			wrist = wrist.lerp(Vector2(866, 494) + shift, flick)
			target = target.lerp(Vector2(670, 298) + shift * 1.4, flick)
			scale_to = lerpf(scale_to, 0.96, flick)
		S.DRIFT, S.BITE:
			wrist += Vector2(-30, 10)
			target += Vector2(clampf(game.lure_yaw - game.yaw, -23, 23) * 5, 37 + sin(4.2 * clock) * 11)
			scale_to = 1.06
			if state == S.BITE:
				target += Vector2(42, 73 + 37 * sin(31 * t))
				strain = 0.25
		S.FIGHT:
			var tug := game.run * 28.0 * sin(22 * clock)
			var hook := 153.0 * exp(-t * 5.0)
			var pump := game.boost_strength()
			var side: float = river.steering * 172.0
			wrist += Vector2(-100 + side * 0.45, -25 - hook + tug * 0.27 - 22 * pump)
			target = Vector2(344 + side + 24 * sin(clock * 3.2), 110 + 35 * game.tension + tug - hook * 1.8 - 48 * pump)
			strain = 0.17 + game.tension * 0.69 + 0.18 * game.run
			scale_to = 1.09 + hook * 0.0014
		S.LAND:
			var lift := smoothstep(0, 0.77, t)
			# Follow the hanging mass, not the hook alone. The last frame's
			# center provides a short lag without feeding back into the fish.
			var load := smoothstep(0.35, 0.73, t) * (1.0 - smoothstep(0.98, SUPPORTED, t))
			var center := fish.transform * Vector3(0.5, 0, 0)
			var offset := Vector2(center.x + 0.22 * framing, -center.y - 0.025)
			var pull := offset.limit_length(0.21) * (108.0 + 87.0 * smoothstep(0.1, 2.0, game.weight))
			lift_pull = lift_pull.lerp(pull * load, 1.0 - exp(-dt * 14.0))
			wrist += Vector2(138, -256) * lift - Vector2(109, 69) * (1.0 - lift)
			target += Vector2(32, -516) * lift - Vector2(210, 98) * (1.0 - lift)
			wrist += lift_pull
			target += lift_pull * 2.3
			strain = 0.78 * (1 - lift) + load * (0.064 + 0.04 * game.weight)
			var lower := smoothstep(SUPPORTED, ROD_AWAY - 0.04, t)
			wrist += Vector2(137, 882) * lower
			target += Vector2(1090, 1550) * lower
			scale_to += 0.37 * lower
	if state in [S.DRIFT, S.FIGHT]:
		wrist += Vector2(-34, -58) * reach
		target += Vector2(85, -48) * reach
	wrist.x = lerpf(720, wrist.x, framing)
	wrist.y -= 104.0 * (1.0 - smoothstep(0.27, 0.63, framing))
	target.x = lerpf(720, target.x, framing)
	var response := 1 - exp(-dt * (25.0 if state == S.CAST or (state == S.LAND and t > 0.7) else 12.0))
	butt = butt.lerp(wrist, response)
	tip = tip.lerp(target, response)
	reel_size = lerpf(reel_size, scale_to, response)
	var root := Geo.ray(butt, 0.56 / reel_size)
	var aim := Geo.ray(tip, 2.25)
	animate_reel(root, aim, flick)
	var end := animate_rod(water, strain, phase, dt)
	var contact := animate_bait(end, water, phase, river.last_burst)
	if runoff.visible: shed_water(t, dt)
	if state == S.LAND and t < 0.48:
		river.tail_exit(fish.to_global(Vector3(0.09, 0, 0)))
	if support.visible:
		support_fish(t - SUPPORTED)
	draw_line(end, contact, phase)


func drop_point(i: int, age: float) -> Vector3:
	return release_points[i] + Vector3(0.23 * cos(i * 2.4), -4.905 * age, 0.08) * age


func shed_water(t: float, dt: float) -> void:
	# Capture each release point once. Detached beads fall in world space
	# even as the camera and fish swing back toward the angler.
	for i in runoff.multimesh.instance_count:
		var age := t - 0.31 - 0.91 * pow(float(i) / runoff.multimesh.instance_count, 1.8)
		var pose := Transform3D.IDENTITY
		if age <= 0 or age > 0.63:
			pose.origin = Vector3.DOWN * 10
		else:
			if age <= dt:
				var x := 0.08 + 0.77 * fposmod(i * 0.618, 1.0)
				var depth := -0.093 * sin(x * PI)
				release_points[i] = fish.to_global(Vector3(x, depth, 0.045 * sin(i * 3.4)))
			pose.origin = drop_point(i, age)
		var radius := 0.0027 + 0.0014 * sin(i * 7.1)
		pose.basis = Basis.from_scale(Vector3(radius, radius * (1.6 + 6.5 * maxf(0, age)), radius))
		runoff.multimesh.set_instance_transform(i, pose)


func animate_bait(end: Vector3, water: Vector3, phase: float, burst: float) -> Vector3:
	var state := game.state
	var t := game.age
	var swing := sin(clock * 3.1) * 0.075 - 0.42 * windup
	var hang := end + Vector3(sin(swing), -cos(swing), 0.25).normalized() * 0.47
	var contact := hang
	var show_lure := state in [S.READY, S.LOAD, S.CAST, S.LOST, S.LAND]
	if state == S.CAST:
		var flight := smoothstep(0.17, 1, phase)
		contact = hang.lerp(water, flight)
		contact.y += sin(flight * PI) * [0.83, 1.52, 0.53][game.cast_style]
		contact.x += sin(flight * PI) * [0.32, -0.18, -0.71][game.cast_style]
	elif state in [S.DRIFT, S.BITE, S.FIGHT]:
		contact = water
		if state == S.FIGHT:
			var duration := game.jump_time()
			var altitude := -0.19 + 0.044 * sin(clock * 5.8)
			var tilt := -0.18
			if game.run > 0 and burst < duration:
				altitude = 4.905 * burst * (duration - burst)
				tilt = lerpf(-1.04, 0.31, burst / duration) + 0.13 * sin(t * 17)
			elif game.run > 0:
				altitude *= smoothstep(duration, duration + 0.18, burst)
			contact += global_basis.inverse() * Vector3.UP * altitude
			var turn := -PI * 0.5 + 1.12 * game.surge_side * smoothstep(0.0, 0.34, game.run)
			place(fish, contact, Vector3.RIGHT, tilt * game.surge_side, game.length_cm * 0.01, turn + 0.24 * sin(t * 7))
			last_swim = fish.basis.orthonormalized()
	elif state == S.LAND:
		var lift := smoothstep(0.0, 0.82, t)
		var landing := Vector2(472 + sin(t * 5.8) * 63, 191 + cos(t * 8.0) * 30)
		if game.landing_style == 1:
			landing = Vector2(520 + sin(t * 7.5) * 120, 268 + sin(t * 5) * 75)
		landing.x = lerpf(720, landing.x, framing)
		var take := smoothstep(0.98, SUPPORTED, t)
		landing = landing.lerp(Vector2(720 + framing * 115, 230), take)
		var depth := lerpf(maxf(0.74, game.length_cm * 0.0175), 0.6 / minf(1.0, framing * 1.72), take)
		contact = water.lerp(Geo.ray(landing, depth), lift)
		contact -= global_basis.inverse() * Vector3.UP * 0.13 * (1 - smoothstep(0.0, 0.18, t))
	for i in lures.size():
		lures[i].visible = i == game.bait and show_lure
		if lures[i].visible:
			place(lures[i], contact, Vector3.ZERO, -1.33 - swing, 1, 0.49 * sin(clock * 2.8))
			if state == S.LAND:
				var lip := lures[i].transform * lures[i].hook
				var kick := sin(clock * 14 + 0.85 * sin(t * 8.6)) * (0.22 + 0.16 * sin(t * 12.1))
				var take := smoothstep(0.98, SUPPORTED, t)
				place(fish, lip, Vector3.RIGHT, lerpf(-PI / 2 + kick, -0.51, take), game.length_cm * 0.01, 0.59 * sin(clock * 7.2 - kick) * (1.0 - take))
				if t < 0.34:
					var turn := last_swim.slerp(fish.basis.orthonormalized(), smoothstep(0.0, 0.34, t))
					fish.basis = turn.scaled(Vector3.ONE * game.length_cm * 0.01)
					fish.position = lip - fish.basis.x
				if t > SUPPORTED:
					# Weight transfers from the taut line to the palm, pivoting at the belly.
					var load := smoothstep(SUPPORTED, ROD_AWAY, t)
					var pivot := support_anchor(0.0)
					var weight := smoothstep(0.08, 2.1, game.weight)
					var sink := load * (0.016 + 0.024 * weight) + 0.009 * sin(load * TAU)
					var dip := (0.12 + 0.12 * weight) * load + 0.044 * sin(load * TAU)
					place(fish, fish.transform * pivot + Vector3(0.035 * load, -sink, 0), pivot,
						-0.51 + dip, game.length_cm * 0.01, -0.16 * sin(PI * load))
				lifted = fish.transform
				# The supporting palm takes the load before the hook rotates clear.
				var release := smoothstep(SUPPORTED, UNHOOKED, t)
				var drop := smoothstep(UNHOOKED, ROD_AWAY, t)
				var free_hook := lip + Vector3(0.087, 0.044, 0.012) * release
				free_hook += Vector3(0.43 * framing, -0.67, 0.07) * drop
				free_hook.x += 0.072 * sin(drop * PI)
				place(lures[i], free_hook, lures[i].hook, -1.33 - swing + 0.92 * release - drop, 1, 0.49 * sin(clock * 2.8))
				contact = lures[i].position
	return contact


func animate_rod(water: Vector3, strain: float, phase: float, dt: float) -> Vector3:
	# Integrate the tip load in the reel frame. The blank bends by rotation
	# only, leaving its arc length and the rigid seat unchanged through a cast.
	var pull := reel.transform.affine_inverse() * water
	var target := Vector2(0, -0.057 - 0.035 * windup)
	if strain > 0:
		target += Vector2(pull.x, pull.y).normalized() * strain * 0.74
	if game.state == S.CAST:
		var lag := Vector2(0.44, 0.52) if game.cast_style != 2 else Vector2(0.78, 0.09)
		target += lag * sin(phase * TAU * 2.0) * (1.0 - smoothstep(0.12, 0.55, phase))
	var steps := maxi(1, ceili(dt * 120))
	for step in steps:
		var h := dt / steps
		bend_speed += ((target - bend) * 440.0 - bend_speed * 24.0) * h
		bend += bend_speed * h
	var axis := Vector3(bend.y, -bend.x, 0).normalized()
	var last := 0.0
	for i in range(2, stations.size()):
		var fraction := float(i - 1) / (stations.size() - 2)
		var angle := bend.length() * smoothstep(0.0, 0.94, fraction)
		blank.set_bone_pose_rotation(stations[i], Quaternion(axis, angle - last) if not axis.is_zero_approx() else Quaternion.IDENTITY)
		last = angle
	return reel.transform * blank.get_bone_global_pose(guides.back()).origin


func draw_line(end: Vector3, contact: Vector3, phase: float) -> void:
	var points := PackedVector3Array()
	points.append(reel.transform * Vector3(traveler.position.x, 0.0478, 0.0022))
	points.append(reel.transform * traveler.position)
	for eye in guides:
		points.append(reel.transform * blank.get_bone_global_pose(eye).origin)
	var sag := 0.014
	if game.state == S.CAST: sag += 0.09 * sin(phase * PI)
	if game.state == S.DRIFT: sag = minf(0.14, game.distance * 0.008) * (1.0 - reach * 0.8)
	if game.state == S.FIGHT: sag *= 1.0 - game.tension
	if game.state == S.LAND: sag += 0.14 * smoothstep(SUPPORTED, UNHOOKED, game.age)
	for i in range(1, LEADER_STEPS + 1):
		var t := float(i) / LEADER_STEPS
		points.append(end.lerp(contact, t) + Vector3.DOWN * (4.0 * t * (1.0 - t) * sag))
	# Continuous camera-facing strand. Keep subpixel mono visible at distance
	# without turning it into an opaque wire or leaving cracks at the guides.
	line.clear_surfaces()
	line.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var p := points[i]
		var tangent := points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]
		var side := p.cross(tangent).normalized() * maxf(0.00036, -p.z * 0.00073)
		line.surface_set_color(Color(0.73, 0.77, 0.71, 0.48) if i > guides.size() else Color(0.65, 0.70, 0.42, 0.63))
		line.surface_add_vertex(p - side)
		line.surface_add_vertex(p + side)
	line.surface_end()


func animate_reel(root: Vector3, aim: Vector3, flick: float) -> void:
	var axis := Basis.looking_at((aim - root).normalized(), Vector3.UP)
	var roll := 0.035 + 0.021 * sin(clock * 1.7) - 0.17 * windup - 0.13 * flick
	if game.state == S.LAND:
		# Roll the reel inward as the elbow lifts, then level it as the lure drops.
		roll += 0.36 * smoothstep(0.12, 0.78, game.age) * (1.0 - smoothstep(1.04, 1.67, game.age))
		roll += 0.0028 * lift_pull.x
	if game.boost_strength() > 0.0:
		var pulse := 1.0 - game.boost / Fishing.BOOST_TIME
		roll -= 0.085 * sin(TAU * pulse) * (1.0 - pulse)
	reel.transform = Transform3D(axis * Basis(Vector3.BACK, roll), root)
	aim_arm(right, 1, -roll * 0.7)
	var thumb_lift := 0.16 * flick - 0.07 * windup + 0.085 * reach + 0.024 * sin(crank) * reach
	right.set_bone_pose_rotation(right.find_bone("Thumb2"), Quaternion(Vector3.RIGHT, thumb_lift))
	handle.rotation.x = crank
	spool.rotation.x = crank * 6.3
	traveler.position.x = 0.012 * sin(crank * 0.41)
	hand.visible = reach > 0.0
	if hand.visible:
		var open := 1.0 - smoothstep(0, 0.94, reach)
		var point := reel.transform * handle.transform * Vector3(-0.027, 0.049, 0)
		point += Vector3(-0.45, -0.31, 0.21) * open
		# The paddle swivels around its axle inside the pinched fingers.
		hand.transform = Transform3D(reel.basis * Basis(Vector3.RIGHT, 0.072 * sin(crank) - 0.18), point)
		aim_arm(left, -1, 0.11 * cos(crank))
		left.set_bone_pose_rotation(left.find_bone("Index1"), Quaternion(Vector3.BACK, 0.37 * open))
		left.set_bone_pose_rotation(left.find_bone("Thumb1"), Quaternion(Vector3.BACK, -0.36 * open))


func aim_arm(bones: Skeleton3D, side: float, roll: float) -> void:
	# Solve from the contact-locked palm toward the shoulder, in rig space.
	# The shoulder rolls forward near full extension, never scaling the arm.
	var frame := global_transform.affine_inverse() * bones.global_transform
	var forearm := bones.find_bone("Forearm")
	var twist := bones.find_bone("Twist")
	var elbow := bones.find_bone("Elbow")
	var wrist := frame * bones.get_bone_global_rest(forearm).origin
	var rest := bones.get_bone_rest(twist).origin.normalized()
	var lower := bones.get_bone_global_rest(elbow).origin.distance_to(bones.get_bone_global_rest(forearm).origin)
	var upper := bones.get_bone_rest(bones.find_bone("Shoulder")).origin.length()
	var portrait := 1.0 - smoothstep(0.3, 0.82, framing)
	var shoulder := Vector3((0.19 + 0.035 * portrait) * side, -0.205, 0.058)
	# Portrait presentation may push the entire catch away from the lens.
	# Move the shoulder plane with it, keeping the sleeve end outside the
	# frustum instead of stretching either bone to reach the camera.
	var extra_depth := maxf(0.0, -wrist.z - 0.49)
	shoulder.z = minf(shoulder.z, wrist.z + 0.525)
	shoulder.y = minf(shoulder.y, wrist.y + 0.08)
	shoulder.x = side * maxf(absf(shoulder.x), extra_depth * framing * Geo.CENTER.x / Geo.FOCAL + 0.116)
	var to_shoulder := shoulder - wrist
	var distance := clampf(to_shoulder.length(), 0.25, lower + upper - 0.017)
	var direction := to_shoulder.normalized()
	var along := (lower * lower + distance * distance - upper * upper) / (2 * distance)
	var pole := Vector3(side * lerpf(0.65, 1.55, portrait), -1, 0).slide(direction).normalized()
	var toward_elbow := direction * along + pole * sqrt(maxf(0, lower * lower - along * along))
	# Constrain deviation and flexion in the palm's own plane. The crank
	# stays in the grip; the elbow, not the carpus, traces its orbit.
	var radial := bones.get_bone_global_rest(bones.find_bone("Index1")).origin - bones.get_bone_global_rest(bones.find_bone("Pinky1")).origin
	radial = radial.slide(rest).normalized()
	var normal := rest.cross(radial)
	var goal := (frame.basis.inverse() * toward_elbow).normalized()
	var side_limit := 0.092 if bones == right else 0.15
	var side_bend := side_limit * tanh(goal.dot(radial) / side_limit)
	var flex_limit := 0.131 if bones == right else 0.29
	var flex := flex_limit * tanh(goal.dot(normal) / flex_limit)
	var palm := (bones.get_bone_global_rest(forearm).origin - bones.get_bone_global_rest(bones.find_bone("Middle1")).origin).normalized()
	var target := (rest + radial * side_bend + normal * flex).normalized()
	var angle := palm.angle_to(target)
	if angle > deg_to_rad(20.0):
		target = palm.slerp(target, deg_to_rad(20.0) / angle)
	var swing := Quaternion(rest, target)
	var wrist_turn := Quaternion(rest, roll * 0.09)
	var forearm_turn := Quaternion(rest, roll * 0.91)
	var arm := frame.basis * Basis(swing * wrist_turn * forearm_turn)
	var to_upper := (direction * distance - arm * rest * lower).normalized()
	# Keep the entire sleeve opening beyond the lower or lateral frustum plane.
	var edge := Vector3(side, 0, framing * Geo.CENTER.x / Geo.FOCAL) if framing < 0.78 else Vector3(0, -1, Geo.CENTER.y / Geo.FOCAL)
	edge = edge.normalized()
	var elbow_point := wrist + arm * rest * lower
	var clearance := (0.11 - elbow_point.dot(edge)) / upper
	if to_upper.dot(edge) < clearance:
		var cosine := minf(clearance, 1.0)
		to_upper = edge * cosine + to_upper.slide(edge).normalized() * sqrt(1.0 - cosine * cosine)
	var hinge := Quaternion(rest, (arm.inverse() * to_upper).normalized())
	bones.set_bone_pose_rotation(bones.find_bone("Carpus"), Quaternion.IDENTITY.slerp(swing * wrist_turn, 0.5))
	bones.set_bone_pose_rotation(forearm, swing * wrist_turn)
	bones.set_bone_pose_rotation(twist, forearm_turn)
	bones.set_bone_pose_rotation(elbow, hinge)
	bones.set_bone_pose_rotation(bones.find_bone("Fold"), Quaternion.IDENTITY.slerp(hinge, 0.5))


func support_anchor(transfer: float) -> Vector3:
	var anchor := fish.belly_anchor()
	if game.length_cm < 26:
		anchor.x += 0.11
	else:
		# Keep the weight over the supporting palm until the other hand is seated.
		anchor.x = lerpf(0.545, anchor.x - (0.038 if game.species > 2 else 0.0), transfer)
		anchor.y *= lerpf(1.15, 1.0, transfer)
	return anchor


func cup_hand(palm: Skeleton3D, approach: float) -> void:
	# Stagger contact from the index finger to the little finger, keeping
	# the palm anchored against the body as the fingertips curl behind it.
	var load := smoothstep(0.14, 2.0, game.weight)
	for i in 4:
		var open := smoothstep(0.02, 0.48 + i * 0.13, approach)
		var finger := palm.find_bone(["Index2", "Middle2", "Ring2", "Pinky2"][i])
		palm.set_bone_pose_rotation(finger, Quaternion(Vector3.RIGHT, (0.21 + 0.038 * i) * open - 0.075 * load))
	palm.set_bone_pose_rotation(palm.find_bone("Thumb1"), Quaternion(Vector3.UP, -0.21 * approach))


func support_fish(t: float) -> void:
	var reach_in := 1.0 - smoothstep(-0.37, -0.04, t)
	var transfer := smoothstep(ROD_AWAY - SUPPORTED + 0.36, ROD_AWAY - SUPPORTED + 0.87, t)
	var belly := fish.transform * support_anchor(transfer) + Vector3(-0.26, -0.41, 0.24) * reach_in
	var tilt := clampf(-fish.basis.x.normalized().y * 0.45, -0.22, 0.12)
	place(support, belly, Vector3.ZERO, tilt, 1, -0.14)
	aim_arm(support.get_node("Skeleton3D"), -1, 0.31 - 0.34 * reach_in)
	cup_hand(support.get_node("Skeleton3D"), reach_in)


func present(t: float) -> void:
	var pose := game.landing_style
	var up := 1.0 - smoothstep(0.0, 0.56, t)
	var center := Vector2(715, 321) if pose == 0 else Vector2(722, 339)
	center += Vector2(7 * sin(clock * 2.4), sin(clock * 3.0) * 8)
	var settle := sin(17 * t) * exp(-3.4 * t)
	var angle := sin(clock * 1.9) * 0.045 + 0.16 * settle - 0.14 * up - (0.23 if pose == 0 else 0.04)
	var size := game.length_cm * 0.01
	var depth := (0.29 + 0.79 * size) / minf(1.0, framing * 1.59)
	if framing > 0.64:
		depth = lerpf(depth, minf(depth, 0.63), smoothstep(0.64, 0.9, framing))
	place(fish, Geo.ray(center, depth), Vector3(0.5, 0, 0), angle, size, 0.16 * sin(clock * 1.64))
	# Turn the suspended fish into the hands without a cut or a change of scale.
	if up > 0 and lifted != Transform3D.IDENTITY:
		fish.transform = lifted.interpolate_with(fish.transform, smoothstep(0.0, 0.55, t))
	var take := 1.0 - smoothstep(0.0, 0.53, t)
	var approach := Vector3(0.23, -0.38, 0.082) * take
	approach.x += 0.046 * sin(PI * take)
	if pinch.visible:
		var jaw := fish.lip_anchor() - Vector3.RIGHT * 0.028
		place(pinch, fish.transform * jaw + approach, Vector3.ZERO, -angle * 0.28, 1, 0.04)
		aim_arm(pinch.get_node("Skeleton3D"), 1, -0.24 + up * 0.23)
		var fingers: Skeleton3D = pinch.get_node("Skeleton3D")
		fingers.set_bone_pose_rotation(fingers.find_bone("Thumb2"), Quaternion(Vector3.BACK, -0.26 * take))
		fingers.set_bone_pose_rotation(fingers.find_bone("Index2"), Quaternion(Vector3.UP, -0.34 * take))
	elif cradle.visible:
		# A second palm under the breast supports trout and larger panfish.
		var breast := Vector3(0.76, fish.belly_anchor().y * 0.97, 0)
		place(cradle, fish.transform * breast + approach, Vector3.ZERO, angle * 0.45, 1, 0.21)
		cradle.basis = cradle.basis.scaled_local(Vector3(-1, 1, 1))
		aim_arm(cradle.get_node("Skeleton3D"), 1, -0.38 + up * 0.32)
		cup_hand(cradle.get_node("Skeleton3D"), take)
	support_fish(t + ROD_AWAY - SUPPORTED)
