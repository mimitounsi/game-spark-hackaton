extends "res://scripts/forest_enemy.gd"

const ROBOT_TEXTURE := preload("res://assets/robots/kaykit/Mannequin Character/Textures/mannequin_texture.png")

var _attack_pose_timer := 0.0
var _attack_flash_light: OmniLight3D
var _robot_meshes: Array[MeshInstance3D] = []
var _visual_yaw_offset := 180.0


func _ready() -> void:
	move_speed = 3.9
	max_health = 78
	damage = 18
	attack_range = 2.1
	attack_cooldown = 1.05
	chase_distance = 20.0
	lose_distance = 30.0
	points_on_death = 0
	super._ready()
	add_to_group("engineer_robot")
	enemy_visual.scale = Vector3(2.35, 2.35, 2.35)
	enemy_visual.rotation_degrees.y = _visual_yaw_offset
	_apply_robot_style(enemy_visual)
	_collect_robot_meshes(enemy_visual)
	_setup_attack_flash()


func _physics_process(delta: float) -> void:
	var attack_before := attack_timer
	super._physics_process(delta)
	_attack_pose_timer = maxf(_attack_pose_timer - delta, 0.0)
	if attack_timer > attack_before + 0.2:
		_trigger_attack_pose()
	_update_attack_pose(delta)


func _apply_robot_style(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		mat.albedo_texture = ROBOT_TEXTURE
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.metallic = 0.05
		mat.roughness = 0.88
		mat.emission_enabled = false
		mesh_node.material_override = mat
		mesh_node.material_overlay = null
	for child in node.get_children():
		_apply_robot_style(child)


func _collect_robot_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_robot_meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_robot_meshes(child)


func _setup_attack_flash() -> void:
	_attack_flash_light = OmniLight3D.new()
	add_child(_attack_flash_light)
	_attack_flash_light.position = Vector3(0.0, 2.4, 0.0)
	_attack_flash_light.light_color = Color(1.0, 0.24, 0.18, 1.0)
	_attack_flash_light.light_energy = 0.0
	_attack_flash_light.omni_range = 5.0
	_attack_flash_light.shadow_enabled = false


func _trigger_attack_pose() -> void:
	_attack_pose_timer = 0.32
	if _attack_flash_light != null:
		_attack_flash_light.light_energy = 2.8
		var tween := get_tree().create_tween()
		tween.tween_property(_attack_flash_light, "light_energy", 0.0, 0.2)


func _update_attack_pose(delta: float) -> void:
	if enemy_visual == null:
		return

	var aggressive_weight := 0.0
	if target != null and is_instance_valid(target):
		var planar := target.global_position - global_position
		planar.y = 0.0
		if planar.length() <= chase_distance:
			aggressive_weight = 1.0

	var pose_weight := aggressive_weight + (_attack_pose_timer / 0.32 if _attack_pose_timer > 0.0 else 0.0)
	pose_weight = clampf(pose_weight, 0.0, 1.4)
	var swing := sin((1.0 - (_attack_pose_timer / 0.32)) * PI) * 26.0 if _attack_pose_timer > 0.0 else 0.0
	var attack_color := clampf((_attack_pose_timer / 0.32), 0.0, 1.0)

	enemy_visual.rotation_degrees.y = _visual_yaw_offset
	enemy_visual.rotation_degrees.x = lerp(enemy_visual.rotation_degrees.x, 12.0 * pose_weight + swing * 0.35, delta * 10.0)
	enemy_visual.rotation_degrees.z = lerp(enemy_visual.rotation_degrees.z, -swing * 0.18, delta * 10.0)
	enemy_visual.position.y = lerp(enemy_visual.position.y, 0.18 + sin(Time.get_ticks_msec() * 0.018) * 0.05 * aggressive_weight, delta * 10.0)

	for mesh in _robot_meshes:
		var base_mat := mesh.material_override as StandardMaterial3D
		if base_mat == null:
			continue
		base_mat.emission_enabled = true
		base_mat.emission = Color(
			0.16 + attack_color * 0.84,
			0.1 + attack_color * 0.12,
			0.12 + attack_color * 0.08,
			1.0
		)
		base_mat.emission_energy_multiplier = 0.25 + attack_color * 1.5


func take_damage(amount: int) -> void:
	super.take_damage(amount)
