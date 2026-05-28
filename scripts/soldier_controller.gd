extends "res://scripts/player_controller.gd"

signal ammo_changed(current: int, reserve: int)
signal score_changed(value: int)

@export var starting_ammo := 18
@export var starting_reserve_ammo := 54
@export var max_reserve_ammo := 180
@export var kill_score := 120

var ammo_current := 0
var ammo_reserve := 0
var score := 0


func _ready() -> void:
	move_speed = 6.8
	run_speed = 13.2
	crouch_speed = 3.2
	backward_speed = 4.4
	acceleration = 15.0
	max_health = 170
	weapons = {
		"Punch": {"damage": 22, "range": 2.5, "cooldown": 0.26},
		"Sword": {"damage": 42, "range": 4.4, "cooldown": 0.34},
		"Axe": {"damage": 60, "range": 3.5, "cooldown": 0.52},
		"Gun": {"damage": 52, "range": 36.0, "cooldown": 0.14},
	}
	ammo_current = starting_ammo
	ammo_reserve = starting_reserve_ammo
	super._ready()
	emit_signal("ammo_changed", ammo_current, ammo_reserve)
	emit_signal("score_changed", score)


func _shoot_gun(damage: int) -> void:
	if ammo_current <= 0:
		attack_timer = 0.08
		_gun_shot_pending = false
		if _snd_empty != null and _snd_empty.stream != null:
			_snd_empty.pitch_scale = randf_range(0.92, 1.08)
			_snd_empty.play()
		emit_signal("ammo_changed", ammo_current, ammo_reserve)
		return

	ammo_current -= 1
	emit_signal("ammo_changed", ammo_current, ammo_reserve)

	var aim_target := _find_gun_target()
	if aim_target != null:
		var target_offset := aim_target.global_position - global_position
		target_offset.y = 0.0
		if target_offset.length() > 0.1:
			_gun_target_yaw = atan2(target_offset.x, target_offset.z)
	else:
		_gun_target_yaw = _cam_yaw

	_gun_aim_timer = 0.12
	_gun_pose_timer = 0.22
	await get_tree().create_timer(0.05).timeout
	if dead:
		_gun_shot_pending = false
		return

	muzzle_light.visible = true
	muzzle_light.light_energy = 28.0
	muzzle_light.omni_range = 7.0
	_muzzle_timer = 0.06
	_shake_amount = 0.055
	_shake_pitch = -2.8
	_shake_yaw = (randf() - 0.5) * 1.0
	_gun_recoil_kick = 1.0
	_gun_recoil_y = 1.0
	_gun_recoil_x = (randf() - 0.5) * 2.0
	_shoulder_recoil = 1.0
	_shoot_visual_timer = 0.14

	if _anim_player != null and _anim_player.has_animation("general/Use_Item"):
		_current_anim = "general/Use_Item"
		_anim_player.play("general/Use_Item", 0.05)
		_hit_anim_timer = 0.45

	if _snd_shot != null and _snd_shot.stream != null:
		_snd_shot.pitch_scale = randf_range(0.88, 1.12)
		_snd_shot.play()

	var target_point: Vector3
	var hit_node: Object = null
	if aim_target != null and is_instance_valid(aim_target):
		hit_node = aim_target
		target_point = aim_target.global_position + Vector3(0.0, 1.2, 0.0)
	else:
		var space_state := get_world_3d().direct_space_state
		var ray_from := camera.global_position
		var ray_to := camera.global_position + (-camera.global_transform.basis.z.normalized() * 36.0)
		var exclude_rids: Array[RID] = [get_rid()]
		for child in find_children("*", "PhysicsBody3D", true, false):
			exclude_rids.append((child as PhysicsBody3D).get_rid())
		var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		query.exclude = exclude_rids
		var ray_result := space_state.intersect_ray(query)
		if ray_result:
			target_point = ray_result["position"]
			hit_node = ray_result["collider"]
		else:
			target_point = ray_to

	_spawn_bullet(muzzle_light.global_position, target_point, hit_node, damage)
	_spawn_muzzle_flash_mesh()
	if _snd_empty != null and _snd_empty.stream != null:
		var t := get_tree().create_timer(0.07)
		t.timeout.connect(func(): _snd_empty.pitch_scale = randf_range(1.2, 1.5); _snd_empty.play())

	camera.h_offset = 0.1
	await get_tree().create_timer(0.05).timeout
	camera.h_offset = 0.0
	_gun_shot_pending = false


func pickup_ammo(amount: int) -> void:
	ammo_reserve = mini(ammo_reserve + amount, max_reserve_ammo)
	if ammo_current <= 0 and ammo_reserve > 0:
		var refill := mini(12, ammo_reserve)
		ammo_current += refill
		ammo_reserve -= refill
	emit_signal("ammo_changed", ammo_current, ammo_reserve)


func pickup_weapon_supply(weapon_name: String, ammo_bonus: int = 0) -> void:
	_set_weapon(weapon_name)
	if ammo_bonus > 0:
		pickup_ammo(ammo_bonus)


func heal(amount: int) -> void:
	if dead:
		return
	health = mini(health + amount, max_health)
	emit_signal("health_changed", health, max_health)


func notify_enemy_killed(points: int = -1) -> void:
	var gained := kill_score if points < 0 else points
	score += gained
	emit_signal("score_changed", score)


func get_score() -> int:
	return score


func get_ammo_text() -> String:
	return "%d | %d" % [ammo_current, ammo_reserve]
