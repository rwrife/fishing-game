extends SceneTree

const Fishing := preload("res://fishing.gd")
const Fish := preload("res://fish.gd")
const Tilt := preload("res://tilt.gd")
const S := Fishing.State
var river
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func tap(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	river._input(event)


func move_mouse(point: Vector2, dragging := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.relative = point - river.hud.to_global(river.pointer)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	river._input(motion)


func mouse_button(point: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = point
	button.pressed = pressed
	river._input(button)


func check_mouse_aim() -> void:
	var g: Fishing = river.game
	g.yaw = 0
	river._process(0.0)
	var first := Vector2(490, 390)
	move_mouse(first)
	river._process(0.016)
	var target: Vector2 = river.project(g.aim_yaw(), g.aim_distance())
	check(target.distance_to(first) < 1 and g.yaw == 0, "Pointing at water should move the target, not the camera")
	mouse_button(first, true)
	var second := Vector2(920, 480)
	move_mouse(second, true)
	var range_at_press := g.aim_distance()
	for i in 36: river._process(1.0 / 60.0)
	target = river.project(g.aim_yaw(), g.aim_distance())
	check(target.distance_to(second) < 1 and g.yaw == 0, "Dragging during a cast must keep the target under the mouse")
	check(absf(g.aim_distance() - range_at_press) < 0.01, "A stationary pointer should keep the target steady")
	check(not g.on_target() and g.release_distance() > g.aim_distance(), "Mouse aim must not set cast power automatically")
	for i in 120:
		if g.on_target(): break
		river._process(1.0 / 60.0)
	check(g.on_target(), "The returning power marker should reach the selected distance")
	mouse_button(second, false)
	check(g.state == S.CAST and river.project(g.cast_yaw, g.cast_distance).distance_to(second) < 1,
		"A release in gold must land on the displayed point")
	var bearing := g.cast_yaw
	move_mouse(Vector2(5, 380))
	river._process(0.05)
	check(g.cast_yaw == bearing, "Mouse motion after release must not move the cast")
	g.enter(S.READY)
	g.yaw = -65
	river._process(0.0)
	move_mouse(Vector2(1370, 64))
	river._process(0.1)
	check(g.yaw == -65, "Hovering over pause must not pan the river")
	move_mouse(Vector2(1438, 375))
	for i in 16: river._process(0.1)
	check(g.yaw > 44, "A stationary pointer at the right edge must keep panning beyond 1.4 seconds")
	var heading := g.yaw
	move_mouse(Vector2(720, 380))
	river._process(0.1)
	check(g.yaw == heading, "Returning from the edge should stop the pan")
	mouse_button(Vector2(720, 380), true)
	move_mouse(Vector2(2, 380), true)
	for i in 22: river._process(0.1)
	check(g.yaw == -90 and g.aim_yaw() < -90, "Aiming left must reach beyond the camera stop")
	move_mouse(Vector2(720, 5), true)
	check(is_equal_approx(g.aim_distance(), g.reach(g.aim_yaw())), "A pointer above the horizon should use full reach")
	mouse_button(Vector2(720, 5), false)
	river.start()


func check_edge_casts() -> void:
	var g: Fishing = river.game
	for side in [-1, 1]:
		g.yaw = 90.0 * side
		river._process(0.0)
		var point := Vector2(720 + side * 684, 427)
		move_mouse(point)
		mouse_button(point, true)
		for i in 90:
			river._process(1.0 / 60.0)
			if g.on_target(): break
		var angle := g.aim_yaw()
		check(angle * side > 120 and g.yaw == 90.0 * side, "Camera should stop but the edge target should keep moving")
		check(g.reach(angle) < river.creek.bank.shore(angle), "Edge casts must not pass through the far bank")
		mouse_button(point, false)
		check(river.project(g.cast_yaw, g.cast_distance).distance_to(point) < 1, "Timed edge casts must reach the visible water under the cursor")
		g.enter(S.DRIFT)
		g.bite_after = 0.01
		g.rng.seed = 13
		g.update(0.05, 0)
		g.update(0.05, 0)
		g.action(true)
		g.update(0.05, 0)
		check(g.state == S.FIGHT and g.fish_yaw * side > 120 and absf(g.yaw) <= 90, "A hooked fish must stay out at the edge without turning the view past its stop")
		g.action(false)
		g.enter(S.READY)
		var cast: Vector2 = river.hud.action_center()
		tap(1, cast, true)
		tap(2, point, true)
		tap(2, point, false)
		check(g.aim_yaw() * side > 120, "A second finger can aim past the view limit")
		tap(1, cast, false)
		check(g.cast_yaw * side > 120, "Releasing the aim finger must preserve the touch cast")
		g.enter(S.READY)
	g.yaw = 0
	river.start()


func check_finger_lengths() -> void:
	var tackle: Node3D = river.tackle
	var grip: Skeleton3D = tackle.grip.get_node("Skeleton3D")
	for pose: Node3D in [tackle.hand, tackle.pinch, tackle.support]:
		var skeleton: Skeleton3D = pose.get_node("Skeleton3D")
		for digit in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for joint in ["2", "3"]:
				var bone: String = digit + joint
				var length := grip.get_bone_rest(grip.find_bone(bone)).origin.length()
				var other := skeleton.get_bone_rest(skeleton.find_bone(bone)).origin.length()
				check(is_equal_approx(length, other), "%s stretches %s" % [pose.name, bone])


func check_wrist(pose: Node3D) -> void:
	var bones: Skeleton3D = pose.get_node("Skeleton3D")
	var wrist := bones.get_bone_global_pose(bones.find_bone("Forearm")).origin
	var elbow := bones.get_bone_global_pose(bones.find_bone("Elbow")).origin
	var knuckle := bones.get_bone_global_pose(bones.find_bone("Middle1")).origin
	check((wrist - knuckle).angle_to(elbow - wrist) < deg_to_rad(22), "%s bends too far from the palm" % pose.name)


func check_sun() -> void:
	var sun: DirectionalLight3D = river.get_node("Sun")
	var g: Fishing = river.game
	var original := g.yaw
	var daylight := sun.global_basis.z
	for sky in [Fishing.Weather.FAIR, Fishing.Weather.SUNSET, Fishing.Weather.RAIN, Fishing.Weather.MIST]:
		g.weather = sky
		river.weather = river.SKIES[sky]
		g.yaw = -70
		river._process(0.0)
		var direction := sun.global_basis.z
		var color := sun.light_color
		var energy := sun.light_energy
		g.yaw = 70
		river._process(0.0)
		check(sun.global_basis.z.is_equal_approx(direction) and sun.light_color == color and sun.light_energy == energy,
			"Turning from river to lake must not change the sun")
		for surface: ShaderMaterial in [river.creek.sky, river.creek.lake]:
			check(direction.is_equal_approx(surface.get_shader_parameter("sun")), "The water and sky must use the same world-space sun")
		if sky == Fishing.Weather.FAIR: daylight = direction
		if sky == Fishing.Weather.SUNSET: check(direction.y < daylight.y, "Golden hour must lower the sun")
	g.yaw = original
	g.weather = Fishing.Weather.FAIR
	river.weather = Vector3.ZERO
	river._process(0.0)


func check_fish_rigs() -> void:
	var fish: Fish = river.tackle.fish
	var models := {}
	for index in Fishing.SPECIES.size():
		fish.set_species(index)
		models[fish.model.scene_file_path] = true
		var tail := fish.bones.find_bone("TailTip")
		var jaw := fish.bones.find_bone("Jaw")
		fish.animate(0.0, false)
		var first := fish.bones.get_bone_global_pose(tail)
		fish.animate(0.12, false)
		check(not first.is_equal_approx(fish.bones.get_bone_global_pose(tail)), "Swimming must move the tail")
		fish.animate(0.0, true)
		var grip := fish.lip_anchor()
		fish.animate(0.21, true)
		check(jaw >= 0 and grip.distance_to(fish.lip_anchor()) > 0.00001, "The grip must follow the moving lower jaw")
	check(models.size() == Fishing.SPECIES.size(), "Each catch needs its own rigged model")


func check_wild_rise() -> void:
	var g: Fishing = river.game
	var wildlife: Node3D = river.creek.wildlife
	g.yaw = -65
	var previous: float = wildlife.rise_at
	wildlife.next_rise = river.clock
	river._process(0.05)
	check(wildlife.rise_at == previous, "Wild feeding jumps belong on the lake")
	g.yaw = 65
	for i in 37: river._process(0.05)
	check(wildlife.hunter.visible and wildlife.hunter.position.y > 0.2, "The lake fish must break the surface to catch a flying insect")
	for i in 15: river._process(0.05)
	check(not wildlife.hunter.visible and wildlife.impacts == 2, "A feeding jump should make separate takeoff and reentry splashes")
	check(g.state == S.READY and g.landed == 0 and g.score == 0, "Wild feeding must not hook or award a fish")


func check_landing() -> void:
	var g: Fishing = river.game
	var tackle: Node3D = river.tackle
	g.length_cm = 45
	g.weight = 1.02
	g.species = 5
	g.distance = Fishing.LANDING_DISTANCE
	g.fighting_time = 4
	g.enter(S.LAND)
	check(river.sounds.players.lift.playing, "Lifting a fish must play the dedicated splash")
	var lure: Node3D = tackle.lures[g.bait]
	var initial_impact: Vector3 = river.splash_point
	river._process(1.0 / 60.0)
	check(tackle.fish.to_global(Vector3.RIGHT).y < 0, "The fish should start the lift underwater")
	for i in 35: river._process(1.0 / 60.0)
	check(not river.tail_submerged and initial_impact.distance_to(river.splash_point) > 0.05,
		"Tail exit should disturb the water at the fish rather than the original hook position")
	var drop: Vector3 = tackle.release_points[0]
	for i in 41: river._process(1.0 / 60.0)
	check(not drop.is_zero_approx() and drop == tackle.release_points[0],
		"A shed bead must keep its release point rather than following the fish")
	var hook: Vector3 = lure.global_transform * lure.hook
	check(tackle.support.visible and hook.distance_to(tackle.fish.to_global(Vector3.RIGHT)) < 0.001,
		"The support hand should arrive while the fish is still hooked")
	for i in 20: river._process(1.0 / 60.0)
	hook = lure.global_transform * lure.hook
	check(lure.is_visible_in_tree() and hook.distance_to(tackle.fish.to_global(Vector3.RIGHT)) > 0.07,
		"The hook should separate before the rod leaves the frame")
	var balance: Vector3 = tackle.fish.to_local(tackle.support.global_position)
	check(balance.x > 0.47 and balance.x < 0.61, "A single palm must support the center of the fish")
	var tilt: float = tackle.fish.basis.x.normalized().y
	var approach: Array[Vector3] = []
	for i in 60:
		river._process(1.0 / 60.0)
		if not tackle.cradle.visible:
			tilt = minf(tilt, tackle.fish.basis.x.normalized().y)
		else:
			approach.append(tackle.fish.to_local(tackle.cradle.global_position))
	check(tilt < 0.37, "The fish should tip onto the supporting palm before the other hand arrives")
	check(g.state == S.SHOW and not tackle.rig.visible and tackle.support.visible and tackle.cradle.visible and not tackle.pinch.visible,
		"Support a trout with two palms rather than a lip grip")
	check_wrist(tackle.support)
	check_wrist(tackle.cradle)
	var moving := 0
	for position in approach:
		var gap := position.distance_to(approach.back()) * g.length_cm * 0.01
		if gap > 0.01 and gap < 0.32: moving += 1
	check(moving >= 15, "The second hand must approach gradually rather than snap onto the fish")
	river.start()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(1440, 810)
	river = load("res://river.tscn").instantiate()
	root.add_child(river)
	river.set_process(false)
	check_finger_lengths()
	check_fish_rigs()
	river.game.rng.seed = 13
	for i in 1500: river._process(1.0 / 60.0)
	check(river.title and river.game.landed > 0, "Title demo must play through the catch")
	tap(0, Vector2(235, 552), true)
	tap(0, Vector2(235, 552), false)
	var g: Fishing = river.game
	check(not river.title and g.landed == 0 and g.state == S.READY, "Start must reset the demo")
	check_sun()
	check_wild_rise()
	check_landing()
	check_mouse_aim()
	check_edge_casts()
	g = river.game
	g.rng.seed = 2
	tap(1, Vector2(103, 720), true)
	tap(1, Vector2(103, 720), false)
	tap(1, Vector2(130, 65), true)
	tap(1, Vector2(130, 65), false)
	check(g.bait == 2 and g.weather == 1, "Touch shortcuts must change tackle and conditions")
	var cast := Vector2(1321, 438)
	tap(1, cast, true)
	tap(2, Vector2(770, 319), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.relative = Vector2(-1040, 0)
	river._input(drag)
	check(g.state == S.LOAD and g.yaw == -90, "A second finger can aim while charging")
	drag.relative.x = 1620
	river._input(drag)
	tap(2, Vector2.ZERO, false)
	check(g.held and g.yaw == 90, "Releasing the aiming finger must not cast")
	tap(1, cast, false)
	check(g.state == S.CAST and g.cast_yaw == 90, "Releasing the action finger must cast")
	for i in 510:
		river._process(1.0 / 60.0)
		if g.state == S.BITE: break
	tap(1, cast, true)
	tap(2, Vector2(145, 470), true)
	g.run = 0.8
	g.surge_side = 1
	var handle: Node3D = river.tackle.handle
	var knob := handle.basis.y
	river._process(1.0 / 60.0)
	check(g.state == S.FIGHT and g.held and g.countering, "Multi-touch counter and reel")
	check(handle.basis.y.is_equal_approx(knob), "The crank should wait until the hand reaches the knob")
	tap(2, Vector2(145, 470), false)
	drag.index = 1
	drag.position = cast + Vector2.LEFT * 85
	river._input(drag)
	river._process(1.0 / 60.0)
	check(g.countering and g.held, "Dragging the reel itself should counter without a second finger")
	g.surge_side = -1
	drag.position = cast + Vector2.RIGHT * 75
	river._input(drag)
	river._process(1.0 / 60.0)
	check(g.countering and g.held, "Reel drag should reverse direction without releasing")
	for i in 12: river._process(1.0 / 60.0)
	check(knob.signed_angle_to(handle.basis.y, Vector3.LEFT) > 0.0, "Reel must turn counterclockwise from the crank side")
	for i in 25:
		river._process(1.0 / 60.0)
		check_wrist(river.tackle.grip)
		check_wrist(river.tackle.hand)
	tap(1, cast, false)
	check(river.reel_side == 0.0 and not g.held, "Lifting the reel finger must clear its steering input")
	check(Tilt.horizontal(0, 20, 0) > 0.3 and Tilt.horizontal(20, 0, 90) > 0.3 and Tilt.horizontal(20, 0, 270) < -0.3,
		"Tilt steering should follow the screen in portrait and both landscape orientations")
	river.tilt.strength = 0.8
	river._process(1.0 / 60.0)
	check(g.countering, "Tilting against the run should steer with no touch")
	tap(2, Vector2(100, 470), true)
	river._process(1.0 / 60.0)
	check(river.steering < 0, "Touch must override a conflicting tilt")
	tap(2, Vector2(100, 470), false)
	river.tilt.disable()
	river.toggle_pause()
	var distance := g.distance
	river._process(0.1)
	check(g.distance == distance and not g.held, "Pause must freeze the fight and release input")
	var option: Vector2 = river.hud.tilt_rect().get_center()
	for down in [true, false]: tap(0, option, down)
	check(river.paused and river.tilt.enabled, "The tilt option must opt in without dismissing the pause menu")
	for down in [true, false]: tap(0, option, down)
	check(river.paused and not river.tilt.enabled, "The tilt option must also let players return to touch only")
	root.size = Vector2i(390, 844)
	await process_frame
	check(river.hud.narrow, "Rotating a phone must enable the full-height layout")
	var screen := root.get_visible_rect().size
	tap(0, screen * Vector2(0.5, 0.93), true)
	tap(0, screen * Vector2(0.5, 0.93), false)
	check(river.title, "Portrait pause menu must return to the demo")
	tap(0, screen * Vector2(0.5, 0.85), true)
	tap(0, screen * Vector2(0.5, 0.85), false)
	g = river.game
	tap(0, screen * Vector2(0.25, 0.9), true)
	tap(0, screen * Vector2(0.25, 0.9), false)
	tap(0, screen * Vector2(0.18, 0.04), true)
	tap(0, screen * Vector2(0.18, 0.04), false)
	check(not river.title and g.bait == 2 and g.weather == 1, "Portrait tackle and weather hit targets")
	cast = screen * Vector2(0.83, 0.9)
	tap(0, cast, true)
	river._process(0.1)
	tap(0, cast, false)
	check(g.state == S.CAST, "A portrait cast must release from the bottom-right control")
	river.queue_free()
	for i in 12: await process_frame
	if not failed: print("Title and touch controls passed")
	quit(1 if failed else 0)
