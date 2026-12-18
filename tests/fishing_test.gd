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
	check(game.state == S.BITE and game.cast_yaw == angle, "The lure must stay on the chosen heading as the camera pans")
	game.action(true)
	check(game.state == S.FIGHT, "Timed strike should hook the fish")
	return game


func _initialize() -> void:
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
