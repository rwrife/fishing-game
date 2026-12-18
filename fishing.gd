extends RefCounted

enum State { READY, LOAD, CAST, DRIFT, BITE, FIGHT, LAND, SHOW, LOST }
enum Cover { TIMBER, RIFFLE, POOL }
enum Weather { FAIR, MIST, RAIN, SUNSET }

const BAITS := ["Craw jig", "Silver minnow", "Firetail spinner"]
const HABITATS := ["Fallen timber", "Rocky shallows", "Open pool"]
const SKIES := ["Clear", "Morning mist", "Rain", "Golden hour"]
const SPECIES := ["Largemouth bass", "Smallmouth bass", "Spotted bass"]
const PREFERRED := [0, 1, 2, 0]
const CAST_TIME := [0.76, 0.91, 0.63]
const BITE_WINDOW := 1.45
const SAFE_LOW := 0.27
const SAFE_HIGH := 0.76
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
var cast_yaw := 0.0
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


func _init() -> void:
	rng.randomize()


func habitat(angle: float) -> int:
	return Cover.TIMBER if angle < -27 else (Cover.POOL if angle > 42 else Cover.RIFFLE)


func reach(angle: float) -> float:
	match habitat(angle):
		Cover.TIMBER: return 8.0
		Cover.RIFFLE: return 14.0
		_: return 24.0


func attraction(fish: int, angle: float, lure: int, sky: int) -> float:
	var factor := 1.0
	if habitat(angle) == fish:
		factor *= 4.0
	if lure == fish:
		factor *= 3.5
	if PREFERRED[sky] == fish:
		factor *= 2.3
	return factor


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
	event.emit(State.keys()[next].to_lower())


func action(down: bool) -> void:
	if held == down:
		return
	held = down
	if not down:
		if state == State.LOAD:
			cast_yaw = yaw
			cast_distance = lerpf(3.0, reach(yaw), power)
			distance = cast_distance
			enter(State.CAST)
		return
	match state:
		State.READY:
			power = 0.38
			cast_style = (cast_style + rng.randi_range(1, 2)) % 3
			enter(State.LOAD)
		State.BITE:
			fish_yaw = cast_yaw
			tension = 0.4
			danger = 0.0
			run = 0.0
			next_run = rng.randf_range(1.0, 1.55)
			control_time = 0.0
			fighting_time = 0.0
			countering = false
			enter(State.FIGHT)
		State.SHOW, State.LOST:
			enter(State.READY)


func choose_fish() -> void:
	var weights := PackedFloat32Array()
	for i in SPECIES.size():
		weights.append(attraction(i, cast_yaw, bait, weather))
	species = rng.rand_weighted(weights)
	length_cm = rng.randi_range(19, [47, 43, 39][species])
	weight = snappedf(pow(length_cm / 39.0, 3) * rng.randf_range(0.89, 1.14), 0.01)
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
			power = 1.0 - absf(fposmod(0.38 + age * 0.9, 2.0) - 1.0)
		State.CAST:
			if age >= CAST_TIME[cast_style]:
				interest = 0.0
				bite_after = rng.randf_range(3.0, 5.2)
				if bait == habitat(cast_yaw):
					bite_after *= 0.72
				if bait == PREFERRED[weather]:
					bite_after *= 0.78
				enter(State.DRIFT)
		State.DRIFT:
			if held:
				distance -= delta * 2.75
			interest += delta * (1.6 if held and bait != 0 else 1.0)
			if distance <= 1.6:
				enter(State.READY)
			elif interest >= bite_after:
				choose_fish()
		State.BITE:
			yaw = lerpf(yaw, cast_yaw, 1.0 - exp(-7.0 * delta))
			if age > BITE_WINDOW:
				lose("Missed strike")
		State.FIGHT:
			fight(delta, steer)
		State.LAND:
			if age > 1.65:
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
	if age >= next_run:
		surge_side = rng.randi_range(0, 1) * 2 - 1
		if absf(fish_yaw) > 70:
			surge_side = -signf(fish_yaw)
		run = rng.randf_range(0.85, 1.5)
		next_run = age + run + rng.randf_range(1.55, 2.4)
		event.emit("run")
	run = maxf(0.0, run - delta)
	countering = run > 0 and steer * surge_side < -0.2
	var pull := 0.29 + 0.026 * weight
	if run > 0:
		pull += 0.13 if countering else 0.52
		fish_yaw += delta * surge_side * (3.0 if countering else 12.0)
	else:
		fish_yaw = move_toward(fish_yaw, cast_yaw + sin(age * 2.7) * 6.0, delta * 9.0)
	fish_yaw = clampf(fish_yaw, -MAX_YAW, MAX_YAW)
	yaw = lerpf(yaw, fish_yaw, 1.0 - exp(-2.6 * delta))
	tension = clampf(tension + delta * (pull - (0.02 if held else 0.72)), 0.0, 1.0)
	if tension <= 0.01 or tension >= 0.99:
		danger += delta
		if danger >= 0.48:
			lose("Line snapped" if tension > 0.5 else "Hook came loose")
			return
	else:
		danger = 0.0
	var controlled := tension >= SAFE_LOW and tension <= SAFE_HIGH
	if controlled:
		control_time += delta
	if held:
		distance -= delta * (3.9 if controlled else 1.15) / (1.0 + weight * 0.16)
	if run > 0 and not countering:
		distance += delta * 0.96
	if distance <= 1.25:
		enter(State.LAND)
