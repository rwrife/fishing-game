extends Node3D

const Fishing := preload("res://fishing.gd")
const S := Fishing.State
const Sounds := preload("res://sounds.gd")
const Tackle := preload("res://tackle.gd")
const Geo := preload("res://geometry.gd")
const Creek := preload("res://creek.gd")
const Splash := preload("res://splash.gd")
const Tilt := preload("res://tilt.gd")
const SKIES := [Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK]

var creek := Creek.new()
var game := Fishing.new(creek.water_depth, creek.bank.shore)
var sounds := Sounds.new()
var tilt := Tilt.new()
var tackle := Tackle.new()
var title := true
var paused := false
var guide := false
var hidden_hud := false
var clock := 0.0
var weather := Vector3.ZERO
var tint := Color.WHITE
var pitch := 0.0
var roll := 0.0
var zoom := 1.0
var lean := Vector3.ZERO
var splash_time := 10.0
var splash_point := Vector3.ZERO
var splash_power := 1.0
var tail_submerged := false
var splash_direction := Vector3.ZERO
var sprays: Array[Splash] = [Splash.new(), Splash.new(), Splash.new()]
var water_point := Vector3.ZERO
var steering := 0.0
var pointer := Vector2.ZERO
var touch_side := 0.0
var held_action := false
var last_look := -INF
var last_burst := 0.0
var mobile := DisplayServer.is_touchscreen_available()
var action_finger := -1
var tilt_finger := -1
var reel_origin := 0.0
var reel_side := 0.0
var look_finger := -1
var look_origin := 0.0

@onready var camera: Camera3D = $Eyes
@onready var hud := $Hud


func _ready() -> void:
	add_child(sounds)
	add_child(tilt)
	add_child(creek)
	for spray in sprays: add_child(spray)
	camera.add_child(tackle)
	camera.environment = creek.environment
	game.event.connect(on_event)
	game.yaw = -8.0
	game.cast_yaw = game.yaw
	game.distance = 10.0
	game.cast_distance = game.distance
	game.bite_after = 3.4
	game.enter(S.DRIFT)


func start() -> void:
	title = false
	paused = false
	guide = false
	lean = Vector3.ZERO
	zoom = 1.0
	held_action = false
	last_look = -INF
	look_finger = -1
	action_finger = -1
	reel_side = 0
	touch_side = 0
	var heading := game.yaw
	game = Fishing.new(creek.water_depth, creek.bank.shore)
	game.event.connect(on_event)
	game.yaw = heading
	sounds.play("click")


func toggle_pause() -> void:
	if guide:
		guide = false
	elif not title:
		paused = not paused
		held_action = false
		look_finger = -1
		action_finger = -1
		tilt_finger = -1
		reel_side = 0
		touch_side = 0
		game.mouse_target = Vector2.ZERO
		last_look = -INF
		if game.state == S.LOAD:
			game.enter(S.READY)
		game.held = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		pointer = Vector2.INF
		last_look = -INF
		if game.state == S.READY: game.mouse_target = Vector2.ZERO
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not title and not paused:
		guide = false
		toggle_pause()


func touch(e: InputEventScreenTouch) -> void:
	mobile = true
	game.mouse_target = Vector2.ZERO
	last_look = -INF
	pointer = hud.to_local(e.position)
	if paused and hud.tilt_rect().has_point(pointer) and not e.canceled:
		if e.pressed:
			tilt_finger = e.index
		elif e.index == tilt_finger:
			tilt_finger = -1
			tilt.toggle()
		return
	if not e.pressed:
		if e.index == tilt_finger: tilt_finger = -1
		if e.index == action_finger:
			action_finger = -1
			reel_side = 0
			game.action(false)
		if e.index == look_finger:
			look_finger = -1
			touch_side = 0
		return
	if hud.click(pointer):
		return
	if guide or paused:
		toggle_pause()
	elif title:
		start()
	elif action_finger < 0 and (pointer.distance_to(hud.action_center()) <= 107 * hud.ui_scale or game.state in [S.SHOW, S.LOST, S.BITE]):
		action_finger = e.index
		reel_origin = e.position.x
		game.action(true)
	elif look_finger < 0:
		look_origin = e.position.x
		look_finger = e.index
		if game.state in [S.READY, S.LOAD]:
			aim_touch_edge(e.position)
		if game.state == S.FIGHT:
			touch_side = -1 if pointer.x < 720 else 1


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch(e)
		return
	if e is InputEventScreenDrag:
		if e.index == action_finger and game.state == S.FIGHT:
			var drag: float = e.position.x - reel_origin
			reel_side = signf(drag) * smoothstep(10.0, 70.0 * hud.ui_scale, absf(drag))
		elif e.index == look_finger:
			if game.state == S.FIGHT:
				touch_side = clampf((e.position.x - look_origin) / 90.0, -1, 1)
			elif game.state in [S.READY, S.LOAD, S.DRIFT]:
				game.yaw = clampf(game.yaw + e.relative.x * 0.16, -90, 90)
				if game.state != S.DRIFT: aim_touch_edge(e.position)
		return
	if e is InputEventMouseMotion:
		pointer = hud.to_local(e.position)
		if not title and not paused and not guide:
			if game.state == S.FIGHT:
				touch_side = clampf((pointer.x - 720.0) / 320.0, -1.0, 1.0)
			elif e.button_mask & MOUSE_BUTTON_MASK_RIGHT or (game.state == S.DRIFT and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
				game.mouse_target = Vector2.ZERO
				game.edge_aim = 0.0
				last_look = -INF
				if game.state in [S.READY, S.LOAD, S.DRIFT]:
					game.yaw = clampf(game.yaw + e.relative.x * 0.145, -90, 90)
			elif game.state == S.READY or (game.state == S.LOAD and game.mouse_target != Vector2.ZERO):
				if game.state == S.READY and hud.over_control(pointer):
					game.mouse_target = Vector2.ZERO
				else:
					aim_mouse()
			elif game.state == S.DRIFT:
				last_look = clock
		return
	if e is InputEventKey and not e.echo and e.pressed:
		match e.keycode:
			KEY_ESCAPE, KEY_P: toggle_pause()
			KEY_H: hidden_hud = not hidden_hud
			KEY_M: AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
			KEY_F:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_ENTER:
				if title and not guide: start()
				elif guide or paused: toggle_pause()
				elif game.state in [S.SHOW, S.LOST]: game.enter(S.READY)
		if not (title or paused or guide):
			match e.keycode:
				KEY_W: game.change_weather()
				KEY_Q: game.select_bait(game.bait - 1)
				KEY_E: game.select_bait(game.bait + 1)
				KEY_1, KEY_2, KEY_3: game.select_bait(e.keycode - KEY_1)
				KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT:
					game.mouse_target = Vector2.ZERO
					game.edge_aim = 0.0
					last_look = -INF
					touch_side = 0.0
	var button: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
	var key: bool = e is InputEventKey and not e.echo and e.keycode == KEY_SPACE
	if e is InputEventMouseButton and e.pressed:
		pointer = hud.to_local(e.position)
		if not (title or paused or guide):
			if e.button_index == MOUSE_BUTTON_WHEEL_UP: game.select_bait(game.bait + 1)
			if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: game.select_bait(game.bait - 1)
	if not (key or button):
		return
	if not e.pressed:
		if held_action:
			if button and game.state == S.LOAD and game.mouse_target != Vector2.ZERO:
				pointer = hud.to_local(e.position)
				aim_mouse()
			game.action(false)
			held_action = false
		return
	if button and hud.click(pointer):
		return
	if guide or paused:
		toggle_pause()
	elif title:
		start()
	else:
		if game.state == S.READY:
			if button: aim_mouse()
			else: game.mouse_target = Vector2.ZERO
		held_action = true
		game.action(true)


func aim_touch_edge(point: Vector2) -> void:
	game.edge_aim = 0.0
	if absf(game.yaw) < Fishing.MAX_YAW: return
	var ray := camera.project_ray_normal(point)
	var angle := rad_to_deg(atan2(ray.x, -ray.z) + camera.rotation.y) + game.yaw
	if signf(game.yaw) * angle > Fishing.MAX_YAW:
		game.edge_aim = angle


func aim_mouse() -> void:
	var screen_point: Vector2 = hud.to_global(pointer)
	if not get_viewport().get_visible_rect().has_point(screen_point): return
	var ray := camera.project_ray_normal(screen_point)
	var angle := rad_to_deg(atan2(ray.x, -ray.z))
	var limit := game.reach(angle)
	# The water is the y=0 plane. Above the horizon, use the longest legal cast.
	var distance := limit
	if ray.y < 0:
		distance = clampf(camera.global_position.y * Vector2(ray.x, ray.z).length() / -ray.y, Fishing.MIN_CAST, limit)
	game.edge_aim = 0.0
	game.mouse_target = Vector2(angle, distance)


func on_event(key: String) -> void:
	match key:
		"cast": sounds.play("cast", -4, [1.12, 0.91, 1.27][game.cast_style])
		"load", "weather", "select":
			sounds.play("click")
		"drift": splash(0.49, Geo.polar(deg_to_rad(game.cast_yaw), 0.92))
		"bite":
			splash(0.68)
			sounds.play("bite")
		"fight":
			splash(0.74)
			touch_side = 0
		"run":
			splash(0.56 + game.length_cm * 0.009, run_spray())
			last_burst = 0
			if look_finger < 0: touch_side = 0
		"land":
			tail_submerged = true
			var kick := Geo.polar(deg_to_rad(game.fish_yaw) + PI / 2, -0.86 * game.surge_side)
			splash(0.47 + game.length_cm * 0.009, kick - Geo.polar(deg_to_rad(game.fish_yaw), 0.35))
		"boost": sounds.play("click", -9, 1.32)
		"show": sounds.play("win", -4)
		"lost": sounds.play("cast", -9, 0.54)


func run_spray() -> Vector3:
	return Geo.polar(deg_to_rad(game.fish_yaw) + PI / 2, 0.65 * game.surge_side)


func splash(strength: float, direction := Vector3.ZERO) -> void:
	spray_at(Geo.polar(deg_to_rad(game.line_yaw()), game.distance), strength, direction)
	if game.state == S.LAND:
		var size := smoothstep(14.0, 61.0, game.length_cm)
		sounds.play("lift", lerpf(-5.0, -1.5, size), lerpf(1.16, 0.89, size))
	elif game.state == S.DRIFT:
		sounds.play("splash", -19.0, 1.5)
	else:
		sounds.play("splash", -12.0 + strength * 6.0, 1.5 - 0.43 * strength)


func spray_at(point: Vector3, strength: float, direction: Vector3) -> void:
	splash_time = 0
	splash_power = strength
	splash_point = point
	splash_direction = direction
	var spray: Splash = sprays.pop_front()
	spray.burst(clock, point, strength, direction)
	sprays.append(spray)


func tail_exit(tail: Vector3) -> void:
	if tail_submerged and tail.y >= 0.0 and game.age > 0.12:
		tail_submerged = false
		tail.y = 0.0
		spray_at(tail, 0.31 + game.length_cm * 0.011, -run_spray() * 1.5)


func demo() -> void:
	match game.state:
		S.READY:
			game.action(false)
			var heading: float = [-57.0, 61.0, 3.0][posmod(game.landed - 1, 3)]
			game.yaw = lerpf(game.yaw, heading, 0.045)
			if game.age > 0.8: game.action(true)
		S.LOAD:
			if game.age > 0.54: game.action(false)
		S.DRIFT:
			if game.shallow(game.lure_yaw, game.distance): game.action(true)
		S.BITE:
			if game.age > 0.47: game.action(true)
		S.FIGHT:
			if game.tension > 0.66: game.action(false)
			if game.tension < 0.36: game.action(true)
			steering = -game.surge_side
		S.SHOW, S.LOST:
			game.action(false)
			if game.age > 2.6: game.action(true)


func _process(delta: float) -> void:
	hud.queue_redraw()
	if paused or guide:
		sounds.mix_loops(false, weather.y, 0.0)
		return
	var dt := minf(0.1, delta)
	clock += dt
	splash_time += dt
	last_burst += dt
	steering = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	if title:
		demo()
	elif steering == 0.0:
		if game.state == S.FIGHT:
			steering = touch_side
			if look_finger < 0 and mobile and (reel_side != 0.0 or touch_side == 0.0):
				steering = reel_side if reel_side != 0.0 else tilt.strength
		elif pointer.is_finite() and (game.mouse_target != Vector2.ZERO or (game.state == S.DRIFT and clock - last_look < 1.4)):
			var side: float = (pointer.x - 720.0) / (720.0 + hud.margin)
			steering = signf(side) * smoothstep(0.76, 0.99, absf(side))
	game.update(dt, steering)
	if game.state == S.FIGHT and game.run > 0 and last_burst >= game.jump_time() and last_burst - dt < game.jump_time():
		splash(0.64 + game.length_cm * 0.013, run_spray())
	weather = weather.lerp(SKIES[game.weather], 1.0 - exp(-dt * 1.4))
	tint = Color.WHITE.lerp(Color("9cadc5"), weather.y).lerp(Color("ffd298"), weather.z).lerp(Color("dbe6ee"), weather.x * 0.55)
	$Sun.light_color = tint
	var winding := game.held and game.state in [S.FIGHT, S.DRIFT]
	update_camera(dt)
	if game.mouse_target != Vector2.ZERO and pointer.is_finite():
		aim_mouse()
	sounds.ambience(dt, weather, camera)
	water_point = Geo.polar(deg_to_rad(game.line_yaw()), game.distance)
	tackle.animate(self, dt, winding)
	creek.animate(self, water_point, splash_point)
	for spray in sprays: spray.animate(clock, tint)
	sounds.mix_loops(winding and tackle.reach >= 1.0, weather.y, game.crank_speed())


func update_camera(dt: float) -> void:
	var kick := 0.0
	var focus := 0.0
	var follow := Vector3.ZERO
	match game.state:
		S.LOAD:
			if game.mouse_target == Vector2.ZERO:
				kick = -4.0 * game.power
				follow = Vector3(-0.021, 0.043, -0.026) * game.power
		S.CAST:
			kick = 23 * sin(game.age * 9.4) * exp(-game.age * 3.2)
			follow = Vector3(0.031, -0.042, 0.035) * sin(game.age / Fishing.CAST_TIME[game.cast_style] * PI)
		S.BITE:
			follow = Vector3(0.044, 0.0, 0.012)
		S.FIGHT:
			kick = sin(clock * 17) * game.run * 1.7 - 9.0 * exp(-game.age * 6.0)
			var run := game.surge_side * minf(game.run, 1.0)
			follow.x = 0.104 * (1 - smoothstep(Fishing.LANDING_DISTANCE, 8, game.distance)) + sin(2.4 * game.age) * 0.027
			follow.y = run * 0.091 + 0.032 * sin(2.8 * game.age)
			follow.z = 0.061 * run - steering * 0.035
			focus = 0.06 + 0.055 * game.tension
		S.LAND:
			var lift := 1.0 - smoothstep(0.64, Tackle.ROD_AWAY, game.age)
			kick = 14.0 * cos(game.age * 4.0) * lift
			follow = Vector3(0.09, -0.087, -0.049) * cos(game.age * 2.2) * lift
		S.SHOW: focus = 0.05
	# Hold the sightline still while pointing; head bob otherwise changes
	# the measured landing distance even when the mouse is stationary.
	if game.mouse_target == Vector2.ZERO:
		lean = lean.lerp(follow, 1.0 - exp(-dt * 5.6))
		zoom = lerpf(zoom, 1 + focus, 1.0 - exp(-5 * dt))
		pitch = 3.3 * sin(clock * 1.7) + kick
		roll = 0.009 * sin(clock * 1.1) + 0.006 * cos(clock * 2.2) + kick * 0.001
		camera.position.y = Geo.HEIGHT + sin(clock * 1.7) * 0.004
	var yaw := clampf(deg_to_rad(game.yaw) + lean.y, -PI / 2, PI / 2)
	camera.rotation = Vector3(Geo.PITCH - pitch * 0.0019 - lean.x, -yaw, -roll - lean.z)
	camera.fov = 52.0 / zoom


func project(angle: float, meters: float) -> Vector2:
	var point := Geo.polar(deg_to_rad(angle), meters)
	if camera.is_position_behind(point):
		return Vector2(-200 - hud.margin if angle < game.yaw else 1640 + hud.margin, 405)
	return hud.to_local(camera.unproject_position(point))
