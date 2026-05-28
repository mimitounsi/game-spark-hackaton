extends CharacterBody3D

signal died(points: int)

@export var move_speed := 4.6
@export var max_health := 52
@export var damage := 14
@export var attack_range := 1.9
@export var attack_cooldown := 0.95
@export var chase_distance := 18.0
@export var lose_distance := 26.0
@export var points_on_death := 120

@onready var detection_area: Area3D = $DetectionArea

static var next_global_attack_time_msec := 0

var gravity := ProjectSettings.get_setting("physics/3d/default_gravity") as float
var health := 0
var attack_timer := 0.0
var dead := false
var target: Node3D
var player_detected := false
var health_bar_root: Node3D
var health_fill: MeshInstance3D
var health_bg: MeshInstance3D
var enemy_visual: Node3D
var _flash_tween: Tween
var _flash_meshes: Array[MeshInstance3D] = []
var _bar_timer := 0.0


func _ready() -> void:
	add_to_group("zombie")
	add_to_group("soldier_enemy")
	health = max_health
	enemy_visual = $ZombieVisual
	detection_area.body_entered.connect(_on_detection_body_entered)
	detection_area.body_exited.connect(_on_detection_body_exited)
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		target = players[0] as Node3D
	_cache_flash_meshes(enemy_visual)
	_create_health_bar()
	_update_health_bar()


func _physics_process(delta: float) -> void:
	if dead:
		return

	_bar_timer = maxf(_bar_timer - delta, 0.0)
	if health_bar_root != null:
		health_bar_root.visible = _bar_timer > 0.0

	if target == null or not is_instance_valid(target):
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			target = players[0] as Node3D

	attack_timer = maxf(attack_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if target == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance <= chase_distance:
		player_detected = true
	elif distance > lose_distance:
		player_detected = false

	if not player_detected:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)
		move_and_slide()
		return

	if distance > 0.05:
		look_at(global_position + to_target.normalized(), Vector3.UP)

	if distance > attack_range:
		var direction := to_target.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 2.0)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 2.0)
		if attack_timer <= 0.0 and _can_attack_now() and target.has_method("take_damage"):
			attack_timer = attack_cooldown
			next_global_attack_time_msec = Time.get_ticks_msec() + int((attack_cooldown + 0.2) * 1000.0)
			target.take_damage(damage)

	move_and_slide()


func take_damage(amount: int) -> void:
	if dead:
		return

	health = maxi(health - amount, 0)
	_flash_damage()
	_show_health_bar()
	_update_health_bar()
	if health == 0:
		dead = true
		if target != null and is_instance_valid(target) and target.has_method("notify_enemy_killed"):
			target.notify_enemy_killed(points_on_death)
		emit_signal("died", points_on_death)
		queue_free()


func get_health_ratio() -> float:
	return float(health) / float(max_health)


func _can_attack_now() -> bool:
	return Time.get_ticks_msec() >= next_global_attack_time_msec


func _on_detection_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_detected = true
		target = body


func _on_detection_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and target == body:
		player_detected = false


func _create_health_bar() -> void:
	health_bar_root = Node3D.new()
	health_bar_root.position = Vector3(0.0, 2.9, 0.0)
	health_bar_root.visible = false
	add_child(health_bar_root)

	health_bg = MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(1.78, 0.28)
	health_bg.mesh = bg_mesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.55, 0.06, 0.06, 0.95)
	bg_mat.emission_enabled = true
	bg_mat.emission = Color(0.42, 0.03, 0.03, 1.0)
	bg_mat.emission_energy_multiplier = 0.8
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	health_bg.material_override = bg_mat
	health_bar_root.add_child(health_bg)

	health_fill = MeshInstance3D.new()
	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(1.68, 0.18)
	health_fill.mesh = fill_mesh
	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fill_mat.albedo_color = Color(1.0, 0.74, 0.74, 0.98)
	fill_mat.emission_enabled = true
	fill_mat.emission = Color(1.0, 0.50, 0.50, 1.0)
	fill_mat.emission_energy_multiplier = 1.0
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	health_fill.material_override = fill_mat
	health_fill.position = Vector3(0.0, 0.0, 0.01)
	health_bar_root.add_child(health_fill)


func _update_health_bar() -> void:
	if health_fill == null:
		return
	var ratio := clampf(get_health_ratio(), 0.0, 1.0)
	health_fill.scale.x = ratio
	health_fill.position.x = -0.84 * (1.0 - ratio)


func _show_health_bar() -> void:
	_bar_timer = 1.25
	if health_bar_root != null:
		health_bar_root.visible = true


func _cache_flash_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_flash_meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_cache_flash_meshes(child)


func _flash_damage() -> void:
	if _flash_meshes.is_empty():
		return
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()
	_apply_damage_overlay(Color(1.0, 0.18, 0.18, 0.95))
	_flash_tween = get_tree().create_tween()
	_flash_tween.tween_method(_update_damage_overlay_alpha, 0.95, 0.0, 0.18)
	_flash_tween.tween_callback(_clear_damage_overlay)

func _apply_damage_overlay(color: Color) -> void:
	for mesh in _flash_meshes:
		var overlay := StandardMaterial3D.new()
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		overlay.albedo_color = color
		overlay.emission_enabled = true
		overlay.emission = color
		overlay.emission_energy_multiplier = 1.3
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_overlay = overlay


func _update_damage_overlay_alpha(alpha: float) -> void:
	for mesh in _flash_meshes:
		var overlay := mesh.material_overlay as StandardMaterial3D
		if overlay == null:
			continue
		var tint := overlay.albedo_color
		tint.a = alpha
		overlay.albedo_color = tint
		overlay.emission = Color(tint.r, tint.g, tint.b, 1.0)


func _clear_damage_overlay() -> void:
	for mesh in _flash_meshes:
		mesh.material_overlay = null
