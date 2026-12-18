extends Node3D

const Geo := preload("res://geometry.gd")
const Bank := preload("res://bank.gd")
var ground := ShaderMaterial.new()


func _ready() -> void:
	var point := preload("res://art/peninsula.glb").instantiate()
	add_child(point)
	ground.shader = preload("res://shingle.gdshader")
	ground.set_shader_parameter("gravel", preload("res://art/ganges_river_pebbles.webp"))
	ground.set_shader_parameter("gravel_normal", preload("res://art/ganges_river_pebbles_normal.webp"))
	ground.set_shader_parameter("sand", preload("res://art/forest_ground_04.webp"))
	ground.set_shader_parameter("sand_normal", preload("res://art/forest_ground_04_normal.webp"))
	ground.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	ground.set_shader_parameter("waves", preload("res://art/wavelets.png"))
	ground.set_shader_parameter("contact", preload("res://art/peninsula_ao.png"))
	point.get_node("Shingle").material_override = ground
	var flint := ShaderMaterial.new()
	flint.shader = preload("res://flint.gdshader")
	flint.set_shader_parameter("grain", preload("res://art/forest_ground_04.webp"))
	flint.set_shader_parameter("noise_map", preload("res://art/surface.png"))
	point.get_node("Flint").material_override = flint
	var bark := Geo.pbr("bark_willow", 0.67)
	bark.albedo_color = Color(1.27, 1.26, 1.19)
	point.get_node("Willow").material_override = bark
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://sedge.gdshader")
	point.get_node("Sedge").material_override = grass
	for mesh: MeshInstance3D in point.get_children():
		mesh.layers = Bank.REFLECTED
