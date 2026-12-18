extends Node

var enabled := false
var unavailable := false
var active := false
var strength := 0.0
var _level := 0.0
var _started := -1
var _sampled := 0
var _orientation: JavaScriptObject
var _permission: JavaScriptObject


func toggle() -> void:
	if enabled:
		disable()
		return
	unavailable = false
	enabled = true
	if not OS.has_feature("web"):
		_started = Time.get_ticks_msec()
		return
	var sensor := JavaScriptBridge.get_interface("DeviceOrientationEvent")
	if sensor == null:
		disable(true)
	elif sensor.requestPermission != null:
		# Safari requires this call during the player's tap, not at page load.
		_permission = JavaScriptBridge.create_callback(_permission_result)
		sensor.requestPermission().then(_permission, _permission)
	else:
		_listen()


func _permission_result(args: Array) -> void:
	if not enabled: return
	if args[0] == "granted":
		_listen()
	else:
		disable(true)


func _listen() -> void:
	_orientation = JavaScriptBridge.create_callback(_sample_web)
	JavaScriptBridge.get_interface("window").addEventListener("deviceorientation", _orientation)
	_started = Time.get_ticks_msec()


static func horizontal(beta: float, gamma: float, angle: float) -> float:
	var pitch := deg_to_rad(beta)
	var rotation := deg_to_rad(angle)
	return sin(deg_to_rad(gamma)) * cos(pitch) * cos(rotation) + sin(pitch) * sin(rotation)


func _sample_web(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	if event.beta == null or event.gamma == null: return
	var window := JavaScriptBridge.get_interface("window")
	var orientation: JavaScriptObject = window.screen.orientation
	var angle := 0.0
	if orientation != null:
		angle = orientation.angle
	elif window.orientation != null:
		angle = window.orientation
	_level = horizontal(event.beta, event.gamma, angle)
	_sampled = Time.get_ticks_msec()
	active = true


func _process(dt: float) -> void:
	if not enabled: return
	var now := Time.get_ticks_msec()
	if not OS.has_feature("web"):
		var acceleration := Input.get_accelerometer()
		if not acceleration.is_zero_approx():
			_level = acceleration.x / 9.81
			_sampled = now
			active = true
	if not active and _started >= 0 and now - _started > 3000:
		disable(true)
		return
	var target := signf(_level) * smoothstep(0.06, 0.36, absf(_level))
	if now - _sampled > 500: target = 0.0
	strength = lerpf(strength, target, 1.0 - exp(-dt * 12.0))


func disable(missing := false) -> void:
	if _orientation != null:
		JavaScriptBridge.get_interface("window").removeEventListener("deviceorientation", _orientation)
		_orientation = null
	enabled = false
	active = false
	unavailable = missing
	strength = 0.0
	_level = 0.0
	_started = -1
	_sampled = 0


func _exit_tree() -> void:
	disable()
