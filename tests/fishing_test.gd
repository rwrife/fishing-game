extends SceneTree

const Fishing := preload("res://fishing.gd")
const S := Fishing.State
const DT := 1.0 / 60.0
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func hook(angle: float, bait: int, sky: int) -> Fishing:
	var game := Fishing.new()
	game.rng.seed = 173 + bait + sky
	game.select_bait(bait)
	game.weather = sky
	game.yaw = angle
	game.action(true)
	for i in 40: game.update(DT, 0)
	game.action(false)
	for i in 510:
		game.update(DT, 0.12)
		if game.state == S.BITE: break
	check(game.state == S.BITE and game.cast_yaw == angle, "Panning must not alter the original cast heading")
	game.action(true)
	check(game.state == S.FIGHT and game.fish_yaw == game.lure_yaw, "Strike must hook at the drifting lure")
	return game


func check_current() -> void:
	var game := Fishing.new()
	game.bite_after = 20
	game.cast_yaw = -50
	game.distance = 7
	game.enter(S.DRIFT)
	for i in 120: game.update(DT, 0)
	check(game.line_yaw() > -45 and game.distance < 7, "The river should sweep a lure downstream independently of aim")
	game.cast_yaw = 65
	game.distance = 16
	game.enter(S.DRIFT)
	for i in 120: game.update(DT, -1)
	check(game.line_yaw() == 65 and game.distance == 16, "A lake cast should stay in slack water while looking away")
	game.action(true)
	for i in 300:
		game.update(DT, 0)
		if game.state != S.DRIFT: break
	check(game.state == S.READY and game.distance > 2.6, "Empty retrieves should stop clear of the gravel point")


func check_sizes() -> void:
	var game := Fishing.new()
	game.rng.seed = 704
	var sizes := {}
	for i in 700:
		game.bait = i % Fishing.BAITS.size()
		game.lure_yaw = [-65, 0, 69][(i / 3) % 3]
		game.weather = i % Fishing.SKIES.size()
		game.choose_fish()
		var fish: Dictionary = Fishing.SPECIES[game.species]
		check(game.length_cm >= fish.cm.x and game.length_cm <= fish.cm.y and game.weight > 0, "Invalid catch size for " + fish.name)
		if not sizes.has(fish.name): sizes[fish.name] = {}
		sizes[fish.name][game.length_cm] = true
	check(sizes.size() == Fishing.SPECIES.size(), "Every fish species must be catchable")
	for name: String in sizes:
		check(sizes[name].size() > 1, "Expected variable lengths for " + name)


func check_shallows() -> void:
	var game := Fishing.new(func(_angle: float, meters: float) -> float: return 0.18 if meters > 18 else 1.2)
	game.cast_yaw = 90
	game.bite_after = 0.1
	for meters in [3.6, 20.0]:
		game.distance = meters
		game.interest = game.bite_after
		game.enter(S.DRIFT)
		for i in 180: game.update(DT, 0)
		check(game.state == S.DRIFT and game.interest == 0, "Neither the gravel apron nor a distant shoal can produce a strike")
	game.action(true)
	for i in 60:
		game.update(DT, 0)
		if game.state == S.BITE: break
	check(game.state == S.BITE and game.distance <= 18, "A lure retrieved into deep water should attract fish again")
	check(game.attraction(6, 65, 1, 0, 15) > game.attraction(6, 65, 1, 0, 22), "Crappie should prefer submerged timber over open lake")


func check_power_reel() -> void:
	var g := hook(72, 2, 0)
	var start := g.distance
	g.update(0.1, 0)
	var normal := start - g.distance
	g.action(false)
	g.update(0.05, 0)
	g.action(true)
	check(g.boost_strength() == 0.0, "Rapid taps should not farm boosts")
	g.tension = 0.6
	g.action(false)
	for i in 20: g.update(DT, 0)
	check(g.boost_ready(), "Easing tension into gold should arm the next pull")
	g.action(true)
	start = g.distance
	g.update(0.1, 0)
	check(start - g.distance > normal * 1.5, "A timed pull should retrieve substantially more line")
	for i in 30: g.update(DT, 0)
	check(g.boost_strength() == 0.0, "Holding the reel must not sustain a boost")


func _initialize() -> void:
	check_current()
	check_sizes()
	check_shallows()
	check_power_reel()
	var game := Fishing.new()
	check(game.attraction(0, -60, 0, 0) > game.attraction(0, -60, 2, 0), "Lure preference")
	check(game.attraction(2, 70, 2, 2) > game.attraction(2, 70, 2, 0), "Weather preference")
	check(game.attraction(1, 0, 1, 1) > game.attraction(1, 88, 1, 1), "Cover preference")
	for i in 4:
		game = hook([-90.0, 0.0, 90.0, -35.0][i], i % 3, i)
		for frame in 2400:
			if game.state == S.FIGHT:
				if game.tension > 0.65: game.action(false)
				if game.tension < 0.35: game.action(true)
			game.update(DT, -game.surge_side)
			if game.state == S.SHOW: break
		check(game.state == S.SHOW and game.landed == 1 and game.points > 0, "A controlled retrieve must land and score exactly once")
		check(game.distance > 2.6, "A hooked fish should be lifted before reaching dry ground")
		game.action(false)
		game.action(true)
		check(game.state == S.READY and game.score == game.points, "Release must return to fishing without losing points")
	for hold in [true, false]:
		game = hook(86, 2, 2)
		game.action(hold)
		for i in 360:
			game.update(DT, 0.0)
			if game.state == S.LOST: break
		check(game.state == S.LOST and game.landed == 0, "Holding or abandoning the line must lose a long fight")
	game = hook(43, 1, 0)
	game.run = 0.8
	game.surge_side = 1
	var start := game.distance
	game.update(0.1, -1.0)
	var win := start - game.distance
	start = game.distance
	game.update(0.1, 1.0)
	check(win > start - game.distance, "Countering the run should recover more line")
	if not failed: print("Fishing simulation passed")
	quit(1 if failed else 0)
