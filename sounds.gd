extends Node

const CLIPS := {
	"insects": preload("res://audio/insects.ogg"),
	"rain": preload("res://audio/rain.ogg"),
	"reel": preload("res://audio/reel.ogg"),
	"click": preload("res://audio/click.ogg"),
	"cast": preload("res://audio/cast.ogg"),
	"bite": preload("res://audio/bite.ogg"),
	"win": preload("res://audio/win.ogg"),
	"splash": preload("res://audio/splash.ogg"),
	"lift": preload("res://audio/lift.ogg"),
}
const BIRDS := [preload("res://audio/warbler.ogg"), preload("res://audio/wren.ogg")]
const FROGS := [preload("res://audio/bullfrog.ogg"), preload("res://audio/chorus.ogg")]
const CURRENT_DB := -22.0
const RIFFLES_DB := -24.0

var players := {}
var current := AudioStreamPlayer3D.new()
var riffles := AudioStreamPlayer3D.new()
var bird := AudioStreamPlayer3D.new()
var frog := AudioStreamPlayer3D.new()
var bird_in := 2.1
var frog_in := 6.8


func _ready() -> void:
	for key in CLIPS:
		var player := AudioStreamPlayer.new()
		var clip: AudioStreamOggVorbis = CLIPS[key]
		clip.loop = key in ["rain", "reel", "insects"]
		player.stream = clip
		add_child(player)
		players[key] = player
	for voice in [bird, frog]:
		voice.unit_size = 8.0
		voice.panning_strength = 0.72
		add_child(voice)
	flow(current, preload("res://audio/creek.ogg"), Vector3(-16.7, 0.1, -3.4), CURRENT_DB)
	flow(riffles, preload("res://audio/riffles.ogg"), Vector3(-6.8, 0.1, -5.6), RIFFLES_DB)
	play("insects", -11)


func flow(source: AudioStreamPlayer3D, clip: AudioStreamOggVorbis, point: Vector3, volume: float) -> void:
	clip.loop = true
	source.stream = clip
	source.position = point
	source.unit_size = point.length()
	source.volume_db = volume
	source.panning_strength = 0.85
	source.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(source)
	source.play()


func ambience(dt: float, weather: Vector3, listener: Camera3D) -> void:
	var dusk := weather.z
	var rain := weather.y
	# Stereo panning alone cannot distinguish a source behind the listener.
	for source in [current, riffles]:
		var bearing := listener.global_position.direction_to(source.global_position)
		var behind := smoothstep(-0.16, 0.89, listener.global_basis.z.dot(bearing))
		var level := (CURRENT_DB if source == current else RIFFLES_DB) - 6.0 * behind - 12.0 * rain
		source.volume_db = lerpf(source.volume_db, level, 1.0 - exp(-dt * 2.3))
		source.attenuation_filter_cutoff_hz = lerpf(8800, 2650, behind)
	players.insects.volume_db = -11.0 + 6.0 * dusk - 12.0 * rain
	bird_in -= dt * (1.0 + weather.x * 0.45 - 0.87 * rain - 0.48 * dusk)
	frog_in -= dt * (1.0 + 1.02 * dusk + 0.69 * rain)
	if bird_in <= 0:
		bird_in = randf_range(6.1, 14.2)
		bird.stream = BIRDS.pick_random()
		bird.position = Vector3(randf_range(-9, 9), randf_range(3, 8), randf_range(-15, -9))
		bird.pitch_scale = randf_range(0.84, 1.13)
		bird.volume_db = randf_range(-8, -3) - rain * 12
		bird.play()
	if frog_in <= 0:
		frog_in = randf_range(9.3, 20.0)
		frog.stream = FROGS.pick_random()
		frog.position = Vector3(randf_range(-9, -4), 0.12, randf_range(-7, 2))
		frog.pitch_scale = randf_range(0.81, 1.09)
		frog.volume_db = randf_range(-13, -8) + 3.0 * dusk + 3.0 * rain
		frog.play()


func play(key: String, volume := -5.0, pitch := 1.0) -> void:
	var player: AudioStreamPlayer = players[key]
	player.volume_db = volume
	player.pitch_scale = pitch
	player.play()


func mix_loops(reeling: bool, rain: float, speed: float) -> void:
	var reel: AudioStreamPlayer = players.reel
	var shower: AudioStreamPlayer = players.rain
	if reeling != reel.playing:
		if reeling:
			play("reel", -6)
		else:
			reel.stop()
	if reeling: reel.pitch_scale = speed / 10.8
	if rain > 0.005:
		if not shower.playing:
			play("rain")
		shower.volume_db = linear_to_db(rain * 0.72)
	else:
		shower.stop()
