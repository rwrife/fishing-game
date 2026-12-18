extends Node3D

const Geo := preload("res://geometry.gd")
const MODELS := [preload("res://art/craw.glb"), preload("res://art/minnow.glb"), preload("res://art/firetail.glb")]
# Hook points in metres relative to the line tie, matching art/blender/tackle.py.
const HOOKS := [Vector3(-0.041, 0.013, 0), Vector3(-0.024, -0.018, 0), Vector3(-0.041, 0, 0)]

var hook: Vector3


func _init(kind: int) -> void:
	hook = HOOKS[kind]
	add_child(Geo.model(MODELS[kind]))
