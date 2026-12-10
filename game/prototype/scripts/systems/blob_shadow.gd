extends MeshInstance3D
class_name MatchBlobShadow

const SHADOW_SHADER = preload("res://scripts/systems/blob_shadow.gdshader")

var target: Node3D
var ground_y := 0.015
var target_ground_offset := 0.0
var base_radius := 0.38
var spread_per_metre := 0.075
var alpha_falloff_per_metre := 0.18
var last_alpha := -1.0

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	mesh = plane
	var shadow_material := ShaderMaterial.new()
	shadow_material.shader = SHADOW_SHADER
	material_override = shadow_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	process_priority = 1

func _process(_delta: float) -> void:
	if not is_instance_valid(target):
		visible = false
		return
	visible = true
	var target_position := target.global_position
	var height := maxf(0.0, target_position.y - target_ground_offset - ground_y)
	global_position = Vector3(target_position.x, ground_y, target_position.z)
	var spread := 1.0 + spread_per_metre * height
	var fade := 1.0 / (1.0 + alpha_falloff_per_metre * height)
	global_scale = Vector3.ONE * (base_radius * spread)
	var alpha := 0.30 * fade
	if absf(alpha - last_alpha) > 0.005:
		var shadow_material := material_override as ShaderMaterial
		shadow_material.set_shader_parameter("shadow_color", Color(0.025, 0.035, 0.03, alpha))
		last_alpha = alpha
