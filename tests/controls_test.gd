extends SceneTree

const Fishing := preload("res://fishing.gd")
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


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(1440, 810)
	river = load("res://river.tscn").instantiate()
	root.add_child(river)
	river.set_process(false)
	check_finger_lengths()
	for i in 1500: river._process(1.0 / 60.0)
	check(river.title and river.game.landed > 0, "Title demo must play through the catch")
	tap(0, Vector2(235, 552), true)
	tap(0, Vector2(235, 552), false)
	var g: Fishing = river.game
	check(not river.title and g.landed == 0 and g.state == S.READY, "Start must reset the demo")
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
	river._process(1.0 / 60.0)
	check(g.state == S.FIGHT and g.held and g.countering, "Multi-touch counter and reel")
	river.toggle_pause()
	var distance := g.distance
	river._process(0.1)
	check(g.distance == distance and not g.held, "Pause must freeze the fight and release input")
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
