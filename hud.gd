extends Node2D

const Fishing := preload("res://fishing.gd")
const Tackle := preload("res://tackle.gd")
const S := Fishing.State
const METERS_PER_FOOT := 0.3048
const CM_PER_INCH := 2.54
const KG_PER_POUND := 0.45359237
const BODY := preload("res://fonts/Barlow-SemiBold.ttf")
const DISPLAY := preload("res://fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const BOLD := preload("res://fonts/BarlowCondensed-ExtraBold.ttf")
const LIME := Color("d3fb44")
const DARK := Color("0b1d1c")
const INK := Color("081917d9")
const SOFT := Color("ccd9d2")
const HOT := Color("ff7048")
const START := Rect2(94, 524, 322, 78)
const HELP := Rect2(94, 615, 322, 64)
const LURE := Rect2(28, 672, 335, 112)
const WEATHER := Rect2(24, 20, 302, 92)
const PAUSE := Rect2(1323, 18, 92, 88)
const SOUND := Rect2(1216, 18, 94, 88)
const RESUME := Rect2(488, 553, 465, 76)
const TOUCH_ACTION := Vector2(1321, 438)

@onready var river := get_parent()
var game: Fishing
var margin := 0.0
var height := 810.0
var narrow := false
var ui_scale := 1.0


func _ready() -> void:
	get_viewport().size_changed.connect(layout)
	layout()


func layout() -> void:
	margin = maxf(0, (get_viewport_rect().size.x - 1440) * 0.5)
	position.x = margin
	height = get_viewport_rect().size.y
	narrow = height > 1250
	ui_scale = clampf(height / 1150, 1.0, 1.87)


func action_center() -> Vector2:
	if narrow:
		return Vector2(1440 - 129 * ui_scale, height - 163 * ui_scale)
	return Vector2(TOUCH_ACTION.x + margin, height * 0.54)


func tilt_rect() -> Rect2:
	if narrow:
		return Rect2(Vector2(720, height) - Vector2(253, 393) * ui_scale, Vector2(506, 76) * ui_scale)
	return Rect2(488, 716, 465, 70)


func draw_tilt() -> void:
	if not river.mobile or not river.paused: return
	var rect := tilt_rect()
	var scale_factor := ui_scale if narrow else 1.0
	rect = Rect2(rect.position / scale_factor, rect.size / scale_factor)
	var label := "TILT STEERING: OFF"
	if river.tilt.enabled:
		label = "TILT STEERING: ON" if river.tilt.active else "TILT: WAITING..."
	elif river.tilt.unavailable:
		label = "TILT UNAVAILABLE / RETRY"
	tab(rect, INK)
	var p := rect.get_center()
	text(label, p.x, p.y + 11, 32, LIME, BOLD, HORIZONTAL_ALIGNMENT_CENTER)


func bait_rect() -> Rect2:
	return LURE.grow_individual(0, 16, 57, 0) if river.mobile else LURE


func over_control(point: Vector2) -> bool:
	if river.hidden_hud: return false
	if narrow:
		var p := point / ui_scale
		return WEATHER.has_point(p) or p.y < 125 or Rect2(24, height / ui_scale - 236, 418, 146).has_point(p)
	return SOUND.has_point(point - position) or PAUSE.has_point(point - position) \
		or WEATHER.has_point(point + position) or bait_rect().has_point(point + position - Vector2(0, height - 810))


func click(point: Vector2) -> bool:
	if narrow: return portrait_click(point / ui_scale)
	var left := point + position
	var right := point - position
	if not (river.title or river.paused or river.guide) and point.y > height - 170:
		left.y -= height - 810
	if SOUND.has_point(right):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	elif river.guide:
		river.toggle_pause()
	elif river.title:
		if HELP.has_point(left):
			river.guide = true
		else:
			river.start()
	elif river.paused:
		if Rect2(488, 641, 465, 68).has_point(point):
			river.start()
			river.title = true
		else:
			river.toggle_pause()
	elif PAUSE.has_point(right):
		river.toggle_pause()
	elif not river.hidden_hud and WEATHER.has_point(left):
		river.game.change_weather()
	elif not river.hidden_hud and bait_rect().has_point(left) and river.game.state == S.READY:
		river.game.select_bait(river.game.bait + 1)
	else:
		return false
	return true


func text(value: String, x: float, y: float, size: int, color := Color.WHITE, font: Font = BODY, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if align == HORIZONTAL_ALIGNMENT_CENTER: x -= width * 0.5
	if align == HORIZONTAL_ALIGNMENT_RIGHT: x -= width
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func center(value: String, y: float, size: int, color := Color.WHITE, font: Font = BODY) -> void:
	text(value, 720, y, size, color, font, HORIZONTAL_ALIGNMENT_CENTER)


func tab(rect: Rect2, color: Color, slant := 13.0) -> void:
	var offset := Vector2(slant, 0)
	draw_colored_polygon([rect.position + offset, Vector2(rect.end.x, rect.position.y), rect.end - offset, Vector2(rect.position.x, rect.end.y)], color)


func fade(rect: Rect2, from: Color, to: Color, vertical := false) -> void:
	var colors := PackedColorArray([from, to, to, from])
	if vertical: colors = PackedColorArray([from, from, to, to])
	draw_polygon([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)], colors)


func _draw() -> void:
	game = river.game
	if narrow:
		draw_portrait()
		return
	if river.guide or river.paused:
		draw_help()
	elif river.title:
		draw_title()
	elif not river.hidden_hud:
		draw_game()
	if not river.hidden_hud or river.title or river.paused:
		draw_sound()


func draw_sound() -> void:
	var p := SOUND.get_center() + position
	draw_circle(p, 27, INK, true, -1, true)
	draw_colored_polygon([p + Vector2(-13, -5), p + Vector2(-7, -5), p + Vector2(0, -11), p + Vector2(0, 11), p + Vector2(-7, 5), p + Vector2(-13, 5)], Color.WHITE)
	if AudioServer.is_bus_mute(0):
		draw_line(p + Vector2(5, -5), p + Vector2(14, 5), HOT, 3, true)
		draw_line(p + Vector2(5, 5), p + Vector2(14, -5), HOT, 3, true)
	else:
		for r in [8, 14]:
			draw_arc(p, r, -0.83, 0.83, 15, Color.WHITE, 2.6, true)


func draw_title() -> void:
	draw_set_transform(-position)
	fade(Rect2(0, 0, 1010, height), Color("041512ef"), Color("07140e00"))
	fade(Rect2(0, height - 240, 1440 + 2 * margin, 240), Color("07140e00"), Color("04181590"), true)
	for i in 3:
		tab(Rect2(106 + i * 13, 123, 13, 20), LIME, 6)
	text("R I V E R    &    L A K E", 160, 141, 20, SOFT)
	text("RIVER", 85, 303, 198, Color.WHITE, DISPLAY)
	text("STRIKE", 68, 449, 205, LIME, DISPLAY)
	var hover := START.has_point(river.pointer + position)
	tab(START, Color.WHITE if hover else LIME)
	text("START FISHING", 137, 576, 37, DARK, DISPLAY)
	var dx := 362 + 4 * sin(river.clock * 4)
	draw_polyline([Vector2(dx - 11, 551), Vector2(dx, 563), Vector2(dx - 11, 575)], DARK, 5, true)
	text("How to play", 124, 655, 24, LIME if HELP.has_point(river.pointer + position) else Color.WHITE)
	draw_line(Vector2(124, 666), Vector2(246, 666), Color("ffffff6a"), 2)
	draw_circle(Vector2(104, 751), 5, LIME)
	text("LIVE    /    CEDAR CREEK", 124, 758, 19, Color.WHITE, BOLD)
	draw_set_transform(Vector2.ZERO)


func draw_help() -> void:
	draw_rect(Rect2(-margin, 0, 1440 + 2 * margin, height), Color("051612e4"))
	center("HOW TO PLAY" if river.guide else "PAUSED", 139, 86, Color.WHITE, DISPLAY)
	var hints := [
		["LOOK", "Swipe the water" if river.mobile else "Move to the left or right edge to pan, or use A / D."],
		["CAST", "Hold CAST for distance. Release to throw." if river.mobile else "Aim, hold left click, then release in gold. Or hold Space."],
		["HOOK", "When STRIKE flashes, tap again to set the hook."],
		["REEL", "Release to lower tension. Reel again in gold for a boost."],
		["COUNTER", "Drag REEL left or right, or enable tilt in Pause." if river.mobile else "Steer against runs with A / D while reeling."],
		["TACTICS", "Tap the lure or weather to switch." if river.mobile else "1–3: lure     W: weather     H: HUD     F: fullscreen"],
		["THE POINT", "River on the left, current seam ahead, lake on the right."],
	]
	for i in hints.size():
		var y := 211 + 53 * i
		text(hints[i][0], 284, y, 27, LIME, BOLD)
		text(hints[i][1], 496, y, 25)
	tab(RESUME, LIME)
	center("GOT IT" if river.guide else "RESUME", 603, 35, DARK, DISPLAY)
	if not river.guide: center("Return to title", 681, 24)
	draw_tilt()


func draw_game() -> void:
	var state := game.state
	if state == S.SHOW:
		draw_result()
		return
	fade(Rect2(-margin, 0, 1440 + 2 * margin, 144), Color("03161186"), Color("00110c00"), true)
	draw_set_transform(position)
	draw_circle(PAUSE.get_center(), 27, INK, true, -1, true)
	for i in [-1, 1]: draw_rect(Rect2(PAUSE.get_center() + Vector2(i * 6 - 2.5, -10), Vector2(5, 20)), Color.WHITE)
	text("%02d  FISH     %05d  PTS" % [game.landed, game.score], 1193, 74, 30, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_set_transform(-position)
	tab(WEATHER, INK)
	text(game.location_name().to_upper(), 62, 63, 36, Color.WHITE, DISPLAY)
	text(Fishing.SKIES[game.weather] + ("   +" if river.mobile else "    [W]"), 63, 94, 25 if river.mobile else 21, LIME)
	draw_set_transform(Vector2.ZERO)
	if state in [S.READY, S.LOAD]:
		draw_bait()
		var d := game.aim_distance()
		var aim: Vector2 = river.project(game.aim_yaw(), d)
		draw_set_transform(aim, 0, Vector2(1, 0.38))
		for i in 4:
			draw_arc(Vector2.ZERO, 27, PI * i / 2 + 0.21, PI * i / 2 + 1.37, 14, Color("0000007f"), 7, true)
			draw_arc(Vector2.ZERO, 27, PI * i / 2 + 0.21, PI * i / 2 + 1.37, 14, LIME, 4, true)
		draw_set_transform(Vector2.ZERO)
		cast_meter(Rect2(470, height - 148, 500, 112))
	elif state == S.DRIFT:
		var offset: float = river.project(game.lure_yaw, game.distance).x - 720
		var side := signf(offset)
		if absf(offset) > 690 + margin:
			text("<  LURE" if side < 0 else "LURE  >", 45 - margin if side < 0 else 1250 + margin, 303, 34, LIME, DISPLAY)
		prompt(drift_prompt())
	elif state == S.BITE:
		tab(Rect2(489, 139, 462, 92), LIME)
		center("STRIKE!   TAP NOW", 203, 55, DARK, DISPLAY)
		draw_rect(Rect2(489, 231, 440 * (1 - game.age / Fishing.BITE_WINDOW), 6), Color.WHITE)
	elif state == S.FIGHT:
		var hint := reel_prompt()
		if game.tension > Fishing.SAFE_HIGH: hint = "EASE OFF!"
		elif game.tension < Fishing.SAFE_LOW: hint = "SLACK!  REEL IN"
		tension_meter("%s    /    %s" % [hint, feet(game.distance)])
		if game.run > 0:
			var counter := "COUNTER LEFT   <" if game.surge_side > 0 else ">   COUNTER RIGHT"
			if game.countering: counter = "RUN BLOCKED"
			tab(Rect2(526, 113, 388, 58), INK)
			center(counter, 153, 34, LIME if game.countering else Color.WHITE, DISPLAY)
	elif state == S.LOST:
		prompt(game.result.to_upper(), HOT)
	if river.mobile and state in [S.READY, S.LOAD, S.DRIFT, S.BITE, S.FIGHT]:
		draw_action(action_center())
		if state == S.FIGHT:
			text("<  TILT OR DRAG REEL  >" if river.tilt.active else "<  DRAG REEL  >", 91 - margin, height - 188, 32, Color.WHITE, BOLD)


func feet(meters: float) -> String:
	return "%.1f ft" % (meters / METERS_PER_FOOT)


func catch_size() -> String:
	return "%.2f lb     /     %.1f in" % [game.weight / KG_PER_POUND, game.length_cm / CM_PER_INCH]


func drift_prompt() -> String:
	if game.shallow(game.lure_yaw, game.distance): return "TOO SHALLOW    /    REEL IN"
	if game.held: return "%s    /    RETRIEVING" % feet(game.distance)
	return "%s    /    %s" % [feet(game.distance), "WAIT OR REEL" if narrow else "WAIT OR HOLD TO RETRIEVE"]


func reel_prompt() -> String:
	if game.boost_strength() > 0: return "POWER REEL!"
	if game.boost_ready(): return "REEL NOW!"
	return "REELING" if game.held else "HOLD TO REEL"


func boost_zone(bar: Rect2) -> void:
	var start := bar.position + Vector2.RIGHT * bar.size.x * Fishing.BOOST_LOW
	var size := Vector2(bar.size.x * (Fishing.BOOST_HIGH - Fishing.BOOST_LOW), bar.size.y)
	draw_rect(Rect2(start, size), Color("ffcf5a"))
	if game.boost_ready() or game.boost_strength() > 0:
		draw_rect(Rect2(start, size).grow(3), Color.WHITE, false, 2.5)
	if game.boost_strength() > 0:
		var flash := game.boost_strength()
		draw_rect(Rect2(start, size).grow(4 + 13 * (1.0 - flash)), Color(1.0, 0.84, 0.38, flash), false, 3)


func draw_action(pos: Vector2) -> void:
	draw_circle(pos, 87, INK, true, -1, true)
	draw_circle(pos, 78, Color.WHITE if game.held else Color(LIME, 0.9), true, -1, true)
	var label := "CAST" if game.state in [S.READY, S.LOAD] else ("HOOK" if game.state == S.BITE else "REEL")
	text(label, pos.x, pos.y + 15, 48, DARK, DISPLAY, HORIZONTAL_ALIGNMENT_CENTER)


func draw_bait() -> void:
	draw_set_transform(-position + Vector2(0, height - 810))
	tab(bait_rect(), INK)
	var x := LURE.position.x
	draw_texture_rect(Tackle.LURES[game.bait], Rect2(x + 21, 700, 104, 53), false)
	text(Fishing.BAITS[game.bait].to_upper(), x + 132, 701 if river.mobile else 719, 34 if river.mobile else 27, Color.WHITE, DISPLAY)
	text(game.aim_tip(), x + 132, 736 if river.mobile else 743, 27 if river.mobile else 17, LIME, BOLD if river.mobile else BODY)
	text("Tap to switch" if river.mobile else "1    2    3    /    SWITCH", x + 132, 766, 23 if river.mobile else 15, SOFT, BOLD)
	draw_set_transform(Vector2.ZERO)


func cast_meter(panel: Rect2) -> void:
	var charging := game.state == S.LOAD
	var aimed := game.mouse_target != Vector2.ZERO
	var power := game.power if charging else game.aim_power()
	var distance := game.release_distance()
	var limit := game.reach(game.aim_yaw())
	var color := HOT if game.shallow(game.aim_yaw(), distance) else LIME
	var left := panel.position.x + 32
	var y := panel.position.y + 35
	var right := panel.end.x - 32
	var label := "RELEASE TO CAST" if charging else ("HOLD CAST" if river.mobile else "HOLD TO CAST")
	var hint := "SWIPE TO AIM" if river.mobile else "EDGE TO PAN"
	if aimed and charging:
		label = "RELEASE NOW!" if game.on_target() else "RELEASE IN GOLD"
		hint = "TARGET   " + feet(game.aim_distance())
	elif not river.mobile and not aimed:
		hint = "A / D TO AIM" if charging else "HOLD SPACE"
	tab(panel, INK)
	text("POWER   %d%%" % roundi(100 * power), left, y, 27, color, BOLD)
	text("%.1f / %s" % [distance / METERS_PER_FOOT, feet(limit)], right, y, 31, Color.WHITE, DISPLAY, HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := Rect2(left, y + 12, right - left, 14)
	draw_rect(bar, Color("ffffff40"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * power, bar.size.y)), color)
	for i in range(1, 4):
		draw_rect(Rect2(left + bar.size.x * i / 4, bar.position.y, 2, bar.size.y), INK)
	if aimed:
		var start := maxf(0, game.aim_power() - Fishing.AIM_TOLERANCE)
		var end := minf(1, game.aim_power() + Fishing.AIM_TOLERANCE)
		var zone := Rect2(left + bar.size.x * start, bar.position.y - 3, bar.size.x * (end - start), bar.size.y + 6)
		draw_rect(zone, Color("ffbf37"))
		draw_rect(zone, Color.WHITE if charging and game.on_target() else DARK, false, 2)
	draw_rect(Rect2(left + bar.size.x * power - 3, y + 8, 6, 22), Color.WHITE)
	text(label, left, y + 56, 21, LIME if charging and game.on_target() else Color.WHITE, BOLD)
	text(hint, right, y + 56, 21, SOFT, BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func tension_meter(message: String) -> void:
	draw_set_transform(Vector2(-436 - margin, height - 810))
	tab(Rect2(465, 662, 510, 112), INK)
	center(message, 708, 34, Color.WHITE if game.danger == 0 else HOT, DISPLAY)
	var bar := Rect2(513, 726, 414, 17)
	draw_rect(bar, Color("a64228"))
	draw_rect(Rect2(513 + 414 * Fishing.SAFE_LOW, 726, 414 * (Fishing.SAFE_HIGH - Fishing.SAFE_LOW), 17), LIME)
	boost_zone(bar)
	draw_rect(Rect2(509 + 414 * game.tension, 720, 8, 29), Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func prompt(message: String, color := Color.WHITE) -> void:
	var width := BOLD.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 66
	tab(Rect2(720 - width * 0.5, 708, width, 59), INK)
	center(message, 746, 25, color, BOLD)


func draw_result() -> void:
	var slide := 152 * (1 - smoothstep(0, 0.42, game.age))
	draw_set_transform(Vector2(0, height - 810 + slide))
	fade(Rect2(-margin, 493, 1440 + 2 * margin, 317), Color("07140e00"), Color("031714f3"), true)
	tab(Rect2(66, 564, 251, 43), LIME)
	text("PERSONAL BEST" if game.record else "CATCH  %02d" % game.landed, 96, 596, 27, DARK, DISPLAY)
	text(Fishing.SPECIES[game.species].name.to_upper(), 58, 686, 79, Color.WHITE, DISPLAY)
	text(catch_size() + "     /     " + Fishing.BAITS[game.bait], 73, 744, 31, Color.WHITE)
	text("+%d PTS" % game.points, 1366, 626, 66, LIME, DISPLAY, HORIZONTAL_ALIGNMENT_RIGHT)
	text("%d IN A ROW    /    %d TOTAL" % [game.streak, game.score], 1366, 666, 24, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	tab(Rect2(1026, 697, 347, 69), LIME)
	text("RELEASE  &  CAST AGAIN", 1060, 743, 31, DARK, DISPLAY)
	draw_set_transform(Vector2.ZERO)


func portrait_click(p: Vector2) -> bool:
	var w := 1440 / ui_scale
	var h := height / ui_scale
	if p.distance_to(Vector2(w - 157, 70)) < 50:
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	elif river.guide:
		river.toggle_pause()
	elif river.title:
		if absf(p.y - h + 122) < 45: river.guide = true
		else: river.start()
	elif river.paused:
		if absf(p.y - h + 122) < 45:
			river.start()
			river.title = true
		else: river.toggle_pause()
	elif p.distance_to(Vector2(w - 60, 70)) < 50:
		river.toggle_pause()
	elif not river.hidden_hud and WEATHER.has_point(p):
		river.game.change_weather()
	elif not river.hidden_hud and river.game.state == S.READY and Rect2(24, h - 236, 418, 146).has_point(p):
		river.game.select_bait(river.game.bait + 1)
	else:
		return false
	return true


func draw_portrait() -> void:
	var w := 1440 / ui_scale
	var h := height / ui_scale
	var mid := w * 0.5
	var scale_ui := Vector2.ONE * ui_scale
	draw_set_transform(Vector2.ZERO, 0, scale_ui)
	if river.guide or river.paused or river.title:
		if river.guide or river.paused:
			draw_rect(Rect2(0, 0, w, h), Color("051612e4"))
			text("HOW TO PLAY" if river.guide else "PAUSED", mid, h * 0.23, 82, LIME, DISPLAY, HORIZONTAL_ALIGNMENT_CENTER)
			var steps := ["River left, seam ahead, lake right.", "Swipe the water to aim.", "Hold CAST for distance, release to throw.", "Tap on STRIKE to set the hook.", "Reel again in gold for a boost.", "Drag REEL sideways or enable tilt in Pause.", "Tap the lure or weather to switch."]
			for i in steps.size():
				text(steps[i], mid, h * 0.32 + i * minf(71, (h * 0.68 - 430) / 6), 32, Color.WHITE, BODY, HORIZONTAL_ALIGNMENT_CENTER)
			draw_tilt()
		else:
			fade(Rect2(0, 0, w, h * 0.61), Color("021512ef"), Color("02151200"), true)
			fade(Rect2(0, h - 420, w, 420), Color("02151200"), Color("021512ee"), true)
			text("R I V E R    &    L A K E", 72, 170, 25, SOFT)
			text("RIVER", 61, 339, 204, Color.WHITE, DISPLAY)
			text("STRIKE", 47, 489, 211, LIME, DISPLAY)
		tab(Rect2(mid - 253, h - 298, 506, 112), LIME)
		var label := "GOT IT" if river.guide else ("RESUME" if river.paused else "START FISHING")
		text(label, mid, h - 223, 52, DARK, DISPLAY, HORIZONTAL_ALIGNMENT_CENTER)
		if not river.guide:
			text("Return to title" if river.paused else "How to play", mid, h - 111, 34, Color.WHITE, BODY, HORIZONTAL_ALIGNMENT_CENTER)
	elif not river.hidden_hud:
		if game.state == S.SHOW:
			fade(Rect2(0, h - 566, w, 566), Color("02151200"), Color("021512ff"), true)
			text("PERSONAL BEST" if game.record else "CATCH %02d" % game.landed, 44, h - 364, 34, LIME, DISPLAY)
			text(Fishing.SPECIES[game.species].name.to_upper(), 40, h - 280, 74, Color.WHITE, DISPLAY)
			text(catch_size() + "     /     +%d PTS" % game.points, 46, h - 212, 38)
			tab(Rect2(38, h - 164, w - 76, 103), LIME)
			text("RELEASE  &  CAST AGAIN", mid, h - 96, 44, DARK, DISPLAY, HORIZONTAL_ALIGNMENT_CENTER)
			return
		tab(WEATHER, INK)
		text(game.location_name().to_upper(), 54, 62, 35, Color.WHITE, DISPLAY)
		text(Fishing.SKIES[game.weather] + "  +", 54, 94, 25, LIME)
		draw_circle(Vector2(w - 60, 70), 35, INK)
		for side in [-1, 1]: draw_rect(Rect2(w - 64 + side * 8, 57, 7, 26), Color.WHITE)
		text("%02d FISH     %05d PTS" % [game.landed, game.score], 49, 151, 29, Color.WHITE, BOLD)
		if game.state in [S.READY, S.LOAD]:
			var distance := game.aim_distance()
			var aim: Vector2 = river.project(game.aim_yaw(), distance) / ui_scale
			draw_arc(aim, 19, 0, TAU, 40, LIME, 4, true)
			tab(Rect2(24, h - 236, 418, 146), INK)
			draw_texture_rect(Tackle.LURES[game.bait], Rect2(47, h - 192, 106, 54), false)
			text(Fishing.BAITS[game.bait].to_upper(), 164, h - 189, 34, Color.WHITE, DISPLAY)
			text(game.aim_tip(), 164, h - 153, 27, LIME, BOLD)
			text("Tap to switch", 164, h - 117, 23, SOFT, BOLD)
			cast_meter(Rect2(26, h - 408, w - 52, 112))
		elif game.state == S.FIGHT:
			var bar := Rect2(66, h - 338, w - 132, 24)
			tab(Rect2(26, h - 422, w - 52, 134), INK)
			var label := "EASE OFF!" if game.tension > Fishing.SAFE_HIGH else "%s   /   %s" % [reel_prompt(), feet(game.distance)]
			if game.run > 0:
				label = "RUN BLOCKED" if game.countering else ("COUNTER LEFT" if game.surge_side > 0 else "COUNTER RIGHT")
			text(label, mid, h - 365, 39, Color.WHITE, DISPLAY, HORIZONTAL_ALIGNMENT_CENTER)
			draw_rect(bar, HOT)
			var start := Fishing.SAFE_LOW
			var end := Fishing.SAFE_HIGH
			draw_rect(Rect2(bar.position + Vector2.RIGHT * bar.size.x * start, Vector2(bar.size.x * (end - start), 24)), LIME)
			boost_zone(bar)
			draw_rect(Rect2(61 + bar.size.x * game.tension, h - 345, 10, 38), Color.WHITE)
		elif game.state in [S.DRIFT, S.BITE, S.LOST]:
			var label := drift_prompt()
			if game.state == S.BITE: label = "STRIKE!   TAP NOW"
			if game.state == S.LOST: label = game.result.to_upper()
			tab(Rect2(29, h - 384, w - 58, 91), LIME if game.state == S.BITE else INK)
			text(label, mid, h - 324, 42, DARK if game.state == S.BITE else Color.WHITE, DISPLAY, HORIZONTAL_ALIGNMENT_CENTER)
		if game.state not in [S.CAST, S.LAND, S.LOST]: draw_action(action_center() / ui_scale)
	if not river.hidden_hud or river.title or river.paused:
		draw_set_transform(Vector2(w - 157 - SOUND.get_center().x, 8) * ui_scale, 0, scale_ui)
		draw_sound()
