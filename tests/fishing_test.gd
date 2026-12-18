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
	game.rng.seed = 2 # A strike even on a poorly matched cast.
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
		game.distance = [7, 12, 21][i % 3]
		game.resolve_bite()
		if game.state != S.BITE: continue
		var fish: Dictionary = Fishing.SPECIES[game.species]
		check(game.length_cm >= fish.cm.x and game.length_cm <= fish.cm.y and game.weight > 0, "Invalid catch size for " + fish.name)
		if not sizes.has(fish.name): sizes[fish.name] = {}
		sizes[fish.name][game.length_cm] = true
	check(sizes.size() == Fishing.SPECIES.size(), "Every fish species must be catchable")
	for name: String in sizes:
		check(sizes[name].size() > 1, "Expected variable lengths for " + name)


func check_shallows() -> void:
	var game := Fishing.new(func(_angle: float, meters: float) -> float: return 0.18 if meters > 18 else 1.2)
	game.rng.seed = 13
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


func check_cast_odds() -> void:
	var g := Fishing.new()
	g.rng.seed = 851
	g.cast_yaw = 65
	g.bait = 1
	g.streak = 3
	for spot in [[15.0, Fishing.Weather.SUNSET], [22.0, Fishing.Weather.SUNSET], [15.0, Fishing.Weather.RAIN]]:
		g.weather = spot[1]
		var bites := 0
		var crappie := 0
		for i in 4000:
			g.distance = spot[0]
			g.interest = 0.0
			g.bite_after = DT
			g.enter(S.DRIFT)
			g.update(DT, 0)
			if g.state == S.BITE:
				bites += 1
				if g.species == 6: crappie += 1
			else:
				g.update(0.1, 0)
				check(g.state == S.LOST and g.streak == 3 and g.landed == 0, "A blank cast cannot reroll or cost a streak")
		var rate := bites / 4000.0
		if spot[0] == 22.0:
			check(absf(rate - 0.30) < 0.025, "A poor open-water match should still draw strikes on about three casts in ten")
		elif g.weather == Fishing.Weather.SUNSET:
			check(absf(rate - 0.50) < 0.025 and crappie > bites * 0.6, "Targeting crappie in timber at sunset should reward about half of casts")
		else:
			check(rate > 0.34 and rate < 0.42, "Less favorable weather should reduce the bite rate in the same cover")


func check_recovery() -> void:
	var g := Fishing.new()
	g.distance = 12.0
	g.enter(S.BITE)
	for i in 96: g.update(DT, 0)
	g.action(true)
	check(g.state == S.FIGHT, "A strike after 1.6 seconds should still hook the fish")
	g.tension = 1.0
	for i in 31: g.update(DT, 0)
	g.action(false)
	for i in 12: g.update(DT, 0)
	check(g.state == S.FIGHT and g.danger == 0, "Backing off after half a second at maximum tension should save the line")


func check_range() -> void:
	var g := Fishing.new()
	g.yaw = -90
	g.action(true)
	g.update((1.0 - 0.38) / 0.9, 0)
	var shown := g.aim_distance()
	check(is_equal_approx(g.aim_power(), 1.0) and shown > g.reach(-45), "Full power should reach farther up the channel than across the timber")
	g.action(false)
	check(is_equal_approx(g.cast_distance, shown), "The meter must predict the actual upstream cast")
	for seconds in [0.0, 0.3, 0.64, 1.0]:
		g.enter(S.READY)
		g.mouse_target = Vector2(65, 15)
		g.action(true)
		g.update(seconds, 0)
		shown = g.release_distance()
		g.action(false)
		check(g.cast_yaw == 65 and is_equal_approx(g.cast_distance, shown), "Release must keep the bearing and use the meter's prediction")
		if seconds < 0.64:
			check(g.cast_distance < 15, "An underpowered cast must land short")
		elif seconds == 0.64:
			check(g.cast_distance == 15, "Releasing within the gold band must land on target")
		else:
			check(g.cast_distance > 15 and g.cast_distance <= g.reach(65), "An overpowered cast should pass the target but stay in range")


func check_long_line() -> void:
	var near := hook(72, 2, 0)
	var far := hook(72, 2, 0)
	near.distance = 6.0
	far.distance = 22.0
	near.update(0.1, 0)
	far.update(0.1, 0)
	check(far.tension > near.tension and 22.0 - far.distance < 6.0 - near.distance,
		"A fish farther out must build tension faster and give up less line")
	near.next_run = 0
	far.next_run = 0
	near.action(false)
	far.action(false)
	var near_start := near.distance
	var far_start := far.distance
	near.update(0.1, 0)
	far.update(0.1, 0)
	check(far.distance - far_start > near.distance - near_start and far.next_run < near.next_run,
		"Long-range runs should take more line and give less recovery time")


func _initialize() -> void:
	check_current()
	check_sizes()
	check_shallows()
	check_power_reel()
	check_cast_odds()
	check_recovery()
	check_range()
	check_long_line()
	var game := Fishing.new()
	check(game.attraction(0, -60, 0, 0, 7) > game.attraction(0, -60, 2, 0, 7), "Lure preference")
	check(game.attraction(2, 70, 2, 2, 22) > game.attraction(2, 70, 2, 0, 22), "Weather preference")
	check(game.attraction(1, 0, 1, 1, 9) > game.attraction(1, 88, 1, 1, 9), "Cover preference")
	check(game.attraction(5, 0, 2, 1, 12) > game.attraction(5, 0, 2, 1, 6), "Trout prefer the deeper seam")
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
