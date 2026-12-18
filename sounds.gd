extends Node

const CLIPS := {
	"creek": preload("res://audio/creek.ogg"),
	"rain": preload("res://audio/rain.ogg"),
	"reel": preload("res://audio/reel.ogg"),
	"click": preload("res://audio/click.ogg"),
	"cast": preload("res://audio/cast.ogg"),
	"bite": preload("res://audio/bite.ogg"),
	"win": preload("res://audio/win.ogg"),
	"splash": preload("res://audio/splash.ogg"),
}

var players := {}


func _ready() -> void:
	for key in CLIPS:
		var player := AudioStreamPlayer.new()
		var clip: AudioStreamOggVorbis = CLIPS[key]
		clip.loop = key in ["rain", "creek", "reel"]
		player.stream = clip
		add_child(player)
		players[key] = player
	play("creek", -8)


func play(key: String, volume := -5.0, pitch := 1.0) -> void:
	var player: AudioStreamPlayer = players[key]
	player.volume_db = volume
	player.pitch_scale = pitch
	player.play()


func mix_loops(reeling: bool, rain: float, load: float) -> void:
	var reel: AudioStreamPlayer = players.reel
	var shower: AudioStreamPlayer = players.rain
	if reeling != reel.playing:
		if reeling:
			play("reel", -6)
		else:
			reel.stop()
	reel.pitch_scale = 1.3 - 0.52 * load
	if rain > 0.005:
		if not shower.playing:
			play("rain")
		shower.volume_db = linear_to_db(rain * 0.72)
	else:
		shower.stop()
