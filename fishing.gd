extends RefCounted

enum State { READY, LOAD, CAST, DRIFT, BITE, FIGHT, LAND, SHOW, LOST }
enum Cover { TIMBER, RIFFLE, POOL }
enum Weather { FAIR, MIST, RAIN, SUNSET }

const BAITS := ["Craw jig", "Silver minnow", "Firetail spinner"]
const HABITATS := ["River timber", "Current seam", "Open lake"]
const SKIES := ["Clear", "Morning mist", "Rain", "Golden hour"]
const SPECIES := [
	{ "name": "Largemouth bass", "cm": Vector2i(23, 56), "condition": 1.55,
		"cover": Cover.TIMBER, "meters": Vector2(6, 16), "bait": 0, "skies": [Weather.FAIR, Weather.SUNSET] },
	{ "name": "Smallmouth bass", "cm": Vector2i(21, 49), "condition": 1.51,
		"cover": Cover.RIFFLE, "meters": Vector2(6, 10), "bait": 1, "skies": [Weather.MIST] },
	{ "name": "Spotted bass", "cm": Vector2i(20, 44), "condition": 1.47,
		"cover": Cover.POOL, "meters": Vector2(16, 24), "bait": 2, "skies": [Weather.RAIN] },
	{ "name": "Yellow perch", "cm": Vector2i(16, 36), "condition": 1.19,
		"cover": Cover.POOL, "meters": Vector2(7, 13), "bait": 1, "skies": [Weather.FAIR] },
	{ "name": "Bluegill", "cm": Vector2i(14, 29), "condition": 2.09,
		"cover": Cover.TIMBER, "meters": Vector2(4.5, 6), "bait": 2, "skies": [Weather.FAIR] },
	{ "name": "Rainbow trout", "cm": Vector2i(25, 61), "condition": 1.14,
		"cover": Cover.RIFFLE, "meters": Vector2(10, 14), "bait": 2, "skies": [Weather.MIST, Weather.RAIN] },
	{ "name": "Black crappie", "cm": Vector2i(18, 39), "condition": 1.69,
		"cover": Cover.TIMBER, "meters": Vector2(12, 18), "bait": 1, "skies": [Weather.SUNSET] },
]
const CAST_TIME := [0.76, 0.91, 0.63]
const MIN_CAST := 3.4
const AIM_TOLERANCE := 0.055
const LANDING_DISTANCE := 2.85
const LANDING_TIME := 2.52
const GRAVEL_APRON := 4.0
const MIN_DEPTH := 0.38
const SNAG_YAW := 65.0
const SNAG_DISTANCE := 15.0
const BITE_WINDOW := 1.70
const SAFE_LOW := 0.27
const SAFE_HIGH := 0.76
const BOOST_LOW := 0.31
const BOOST_HIGH := 0.52
const BOOST_TIME := 0.46
const MAX_YAW := 90.0
const WEATHER_TIME := 85.0

signal event(name: String)

var state := State.READY
var age := 0.0
var yaw := 0.0
var bait := 1
var weather := Weather.FAIR
var weather_time := 0.0
var held := false
var power := 0.0
var charge_start := 0.0
var mouse_target := Vector2.ZERO # World bearing in degrees and range in metres.
var edge_aim := 0.0
var cast_yaw := 0.0
var lure_yaw := 0.0
var cast_style := 0
var landing_style := 0
var distance := 0.0
var cast_distance := 0.0
var interest := 0.0
var bite_after := 0.0
var tension := 0.0
var fish_yaw := 0.0
var run := 0.0
var fighting_time := 0.0
var next_run := 0.0
var surge_side := 1
var countering := false
var danger := 0.0
var control_time := 0.0
var boost := 0.0
var released_for := 0.0
var species := 0
var weight := 0.0
var length_cm := 0
var points := 0
var score := 0
var landed := 0
var streak := 0
var best := 0.0
var record := false
var result := ""
var rng := RandomNumberGenerator.new()
var measure_depth: Callable
var shoreline: Callable


func _init(depth_at := Callable(), shore_at := Callable()) -> void:
	measure_depth = depth_at
	shoreline = shore_at
	rng.randomize()


func habitat(angle: float) -> int:
	return Cover.TIMBER if angle < -27 else (Cover.POOL if angle > 42 else Cover.RIFFLE)


func reach(angle: float) -> float:
	var limit := 24.0
	match habitat(angle):
		Cover.TIMBER: limit = 8.0 + 4.0 * smoothstep(54.0, 78.0, -angle)
		Cover.RIFFLE: limit = 14.0
	# Past a camera stop the far bank can be closer than the usual cast limit.
	if absf(angle) > MAX_YAW and shoreline.is_valid():
		limit = minf(limit, shoreline.call(angle) - 0.35)
	return limit


func near_snags(angle: float, meters: float) -> bool:
	var offset := Vector2.UP.rotated(deg_to_rad(angle - SNAG_YAW)) * meters
	return offset.distance_to(Vector2.UP * SNAG_DISTANCE) < 3.35


func shallow(angle: float, meters: float) -> bool:
	return meters <= GRAVEL_APRON or (measure_depth.is_valid() and measure_depth.call(angle, meters) < MIN_DEPTH)


func location_name() -> String:
	var aiming := state in [State.READY, State.LOAD]
	var angle := aim_yaw() if aiming else line_yaw()
	var meters := aim_distance() if aiming else distance
	if near_snags(angle, meters): return "Mossy stumps"
	if shallow(angle, meters): return "Shallows"
	return HABITATS[habitat(angle)]


func attraction(fish: int, angle: float, lure: int, sky: int, meters: float) -> float:
	var profile: Dictionary = SPECIES[fish]
	var cover := Cover.TIMBER if near_snags(angle, meters) else habitat(angle)
	var zone: Vector2 = profile.meters
	var miss := absf(meters - clampf(meters, zone.x, zone.y))
	var factor := lerpf(1.0, 0.2, smoothstep(0.0, 4.0, miss))
	if cover != profile.cover: factor *= 0.12
	if lure != profile.bait: factor *= 0.28
	if sky not in profile.skies: factor *= 0.48
	return factor


func aim_tip() -> String:
	var angle := aim_yaw()
	var meters := aim_distance()
	if shallow(angle, meters): return "Too shallow"
	var best := 0.0
	var tip := ""
	for i in SPECIES.size():
		var profile: Dictionary = SPECIES[i]
		var fit := attraction(i, angle, profile.bait, weather, meters)
		if fit > best or (fit == best and profile.bait == bait):
			best = fit
			tip = profile.name if bait == profile.bait else "Try " + BAITS[profile.bait]
	return tip


func aim_yaw() -> float:
	if mouse_target != Vector2.ZERO: return mouse_target.x
	return edge_aim if edge_aim != 0.0 else yaw


func aim_distance() -> float:
	if mouse_target != Vector2.ZERO: return mouse_target.y
	return lerpf(MIN_CAST, reach(aim_yaw()), power if state == State.LOAD else 0.38)


func aim_power() -> float:
	return inverse_lerp(MIN_CAST, reach(aim_yaw()), aim_distance())


func on_target() -> bool:
	return mouse_target != Vector2.ZERO and absf(power - aim_power()) <= AIM_TOLERANCE


func release_distance() -> float:
	if state != State.LOAD or on_target(): return aim_distance()
	return lerpf(MIN_CAST, reach(aim_yaw()), power)


func line_yaw() -> float:
	if state in [State.FIGHT, State.LAND]: return fish_yaw
	if state in [State.DRIFT, State.BITE]: return lure_yaw
	return cast_yaw


func limit_line(angle: float, initial: float) -> float:
	# An off-axis cast can drift back into view, but not farther behind the angler.
	return clampf(angle, minf(-MAX_YAW, initial), maxf(MAX_YAW, initial))


func jump_time() -> float:
	return 0.22 + 0.005 * length_cm


func boost_ready() -> bool:
	return released_for >= 0.16 and tension >= BOOST_LOW and tension <= BOOST_HIGH


func boost_strength() -> float:
	if state != State.FIGHT or not held: return 0.0
	return smoothstep(0.0, BOOST_TIME, boost)


func crank_speed() -> float:
	if state == State.DRIFT: return 13.4
	return 13.2 - tension * 3.6 + 4.6 * boost_strength()


func drift(delta: float) -> void:
	# The river sweeps the lure past the point and slackens in the lake.
	var point := Vector2.UP.rotated(deg_to_rad(lure_yaw)) * distance
	var flow := (1.0 - smoothstep(-3.0, 7.0, point.x)) * (1.0 - smoothstep(25.0, 42.0, lure_yaw))
	if flow > 0:
		var current := 0.66 + 0.34 * smoothstep(5.0, 16.0, -point.x)
		point += Vector2(0.68, -0.21) * current * flow * delta
		lure_yaw = limit_line(rad_to_deg(Vector2.UP.angle_to(point)), cast_yaw)
		distance = clampf(point.length(), minf(distance, MIN_CAST), reach(lure_yaw))
	if held:
		distance -= delta * 3.35


func select_bait(index: int) -> void:
	if state == State.READY:
		bait = posmod(index, BAITS.size())
		event.emit("select")


func change_weather() -> void:
	weather = (weather + 1) % SKIES.size()
	weather_time = 0.0
	event.emit("weather")


func enter(next: State) -> void:
	state = next
	age = 0.0
	if next != State.LOAD:
		mouse_target = Vector2.ZERO
		edge_aim = 0.0
	if next == State.DRIFT:
		lure_yaw = cast_yaw
	event.emit(State.keys()[next].to_lower())


func action(down: bool) -> void:
	if held == down:
		return
	held = down
	if not down:
		if state == State.LOAD:
			cast_yaw = aim_yaw()
			cast_distance = release_distance()
			distance = cast_distance
			enter(State.CAST)
		return
	match state:
		State.READY:
			charge_start = 0.0 if mouse_target != Vector2.ZERO else 0.38
			power = charge_start
			cast_style = (cast_style + rng.randi_range(1, 2)) % 3
			enter(State.LOAD)
		State.BITE:
			fish_yaw = lure_yaw
			tension = 0.4
			danger = 0.0
			run = 0.0
			next_run = rng.randf_range(1.0, 1.55)
			control_time = 0.0
			fighting_time = 0.0
			countering = false
			boost = 0.0
			released_for = 0.0
			enter(State.FIGHT)
		State.FIGHT:
			if boost_ready():
				boost = BOOST_TIME
				event.emit("boost")
			released_for = 0.0
		State.SHOW, State.LOST:
			enter(State.READY)


func resolve_bite() -> void:
	var weights := PackedFloat32Array()
	var best := 0.0
	for i in SPECIES.size():
		var fit := attraction(i, lure_yaw, bait, weather, distance)
		best = maxf(best, fit)
		weights.append(fit)
	# One opportunity per cast, independent of frame rate and time left waiting.
	# Use the best local match so a crowded habitat doesn't get extra rolls.
	var quality := smoothstep(0.10, 1.0, best)
	if rng.randf() >= lerpf(0.30, 0.50, quality):
		result = "No bite / cast again"
		enter(State.LOST)
		return
	species = rng.rand_weighted(weights)
	var profile: Dictionary = SPECIES[species]
	length_cm = rng.randi_range(profile.cm.x, profile.cm.y)
	# Fulton's condition factor: K = 100 * grams / centimetres cubed.
	weight = snappedf(profile.condition * pow(length_cm, 3) * rng.randf_range(0.89, 1.14) / 100000.0, 0.01)
	landing_style = 0 if length_cm >= 32 else 1
	enter(State.BITE)


func lose(reason: String) -> void:
	result = reason
	streak = 0
	enter(State.LOST)


func update(delta: float, steer: float) -> void:
	age += delta
	weather_time += delta
	if weather_time >= WEATHER_TIME and state == State.READY:
		change_weather()
	if state in [State.READY, State.LOAD, State.CAST, State.DRIFT]:
		yaw = clampf(yaw + steer * 74.0 * delta, -MAX_YAW, MAX_YAW)
	match state:
		State.LOAD:
			power = 1.0 - absf(fposmod(charge_start + age * 0.9, 2.0) - 1.0)
		State.CAST:
			if age >= CAST_TIME[cast_style]:
				interest = 0.0
				bite_after = rng.randf_range(3.0, 5.2)
				enter(State.DRIFT)
		State.DRIFT:
			drift(delta)
			if distance <= LANDING_DISTANCE:
				enter(State.READY)
			elif shallow(lure_yaw, distance):
				interest = 0.0
			else:
				interest += delta * (1.6 if held and bait != 0 else 1.0)
				if interest >= bite_after:
					resolve_bite()
		State.BITE:
			yaw = lerpf(yaw, clampf(lure_yaw, -MAX_YAW, MAX_YAW), 1.0 - exp(-7.0 * delta))
			if age > BITE_WINDOW:
				lose("Missed strike")
		State.FIGHT:
			fight(delta, steer)
		State.LAND:
			if age > LANDING_TIME:
				landed += 1
				streak += 1
				record = weight > best
				best = maxf(best, weight)
				points = roundi((weight * 400.0 + 220.0 * control_time / fighting_time) * (1.0 + 0.15 * (streak - 1)))
				score += points
				enter(State.SHOW)
		State.LOST:
			if age > 1.8:
				enter(State.READY)


func fight(delta: float, steer: float) -> void:
	fighting_time += delta
	var long_line := smoothstep(7.0, 24.0, distance)
	if not held:
		released_for += delta
		boost = 0.0
	if age >= next_run:
		surge_side = rng.randi_range(0, 1) * 2 - 1
		if absf(fish_yaw) > 70:
			surge_side = -signf(fish_yaw)
		run = rng.randf_range(0.85, 1.5)
		next_run = age + run + rng.randf_range(1.55, 2.4) * (1.0 - 0.28 * long_line)
		event.emit("run")
	run = maxf(0.0, run - delta)
	countering = run > 0 and steer * surge_side < -0.2
	var pull := 0.29 + 0.026 * weight + 0.085 * long_line
	var heading := fish_yaw
	if run > 0:
		pull += 0.13 if countering else 0.52
		heading += delta * surge_side * (3.0 if countering else 12.0)
	else:
		heading = move_toward(fish_yaw, lure_yaw + sin(age * 2.7) * 6.0, delta * 9.0)
	heading = limit_line(heading, lure_yaw)
	if distance <= reach(heading):
		fish_yaw = heading
	yaw = lerpf(yaw, clampf(fish_yaw, -MAX_YAW, MAX_YAW), 1.0 - exp(-2.6 * delta))
	tension = clampf(tension + delta * (pull - (0.02 if held else 0.72)), 0.0, 1.0)
	if tension <= 0.01 or tension >= 0.99:
		danger += delta
		if danger >= 0.60:
			lose("Line snapped" if tension > 0.5 else "Hook came loose")
			return
	else:
		danger = 0.0
	var controlled := tension >= SAFE_LOW and tension <= SAFE_HIGH
	if controlled:
		control_time += delta
	if held:
		var retrieve := 4.65 + 3.35 * boost_strength() if controlled else 1.15
		distance -= delta * retrieve / (1.0 + weight * 0.16 + long_line * 0.46)
		boost = maxf(0.0, boost - delta)
	if run > 0 and not countering:
		distance = minf(reach(fish_yaw), distance + delta * (0.96 + 0.57 * long_line))
	if distance <= LANDING_DISTANCE:
		distance = LANDING_DISTANCE
		enter(State.LAND)
