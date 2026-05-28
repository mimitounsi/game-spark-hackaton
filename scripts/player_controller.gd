extends CharacterBody3D

signal health_changed(current: int, maximum: int)
signal player_died
signal weapon_changed(weapon_name: String, damage: int, range_value: float)

const ANIM_MOVE := preload("res://assets/characters/animations/Rig_Medium/Rig_Medium_MovementBasic.glb")
const ANIM_GENERAL := preload("res://assets/characters/animations/Rig_Medium/Rig_Medium_General.glb")

@export var move_speed := 5.2
@export var run_speed := 10.0
@export var crouch_speed := 2.2
@export var backward_speed := 3.5
@export var turn_speed := 10.0
@export var acceleration := 12.0
@export var jump_height := 1.6
@export var mouse_sensitivity := 0.003
@export var max_health := 100
@export var joystick_deadzone := 0.2
@export var joystick_look_sensitivity := 2.8
@export var camera_distance := 7.6
@export var camera_height := 2.9
@export var camera_side_offset := 0.9
@export var camera_look_height := 1.45
@export var camera_collision_margin := 0.22

@onready var pivot: Node3D = $Pivot
@onready var camera_pitch: Node3D = $Pivot/CameraPitch
@onready var camera: Camera3D = $Pivot/CameraPitch/Camera3D
@onready var gun_ray: RayCast3D = $Pivot/CameraPitch/Camera3D/GunRay
@onready var weapon_socket: Node3D = $WeaponSocket
@onready var sword_model: Node3D = $WeaponSocket/SwordWeapon
@onready var axe_model: Node3D = $WeaponSocket/AxeWeapon
@onready var gun_model: Node3D = $WeaponSocket/CrossbowWeapon
@onready var muzzle_light: OmniLight3D = $WeaponSocket/MuzzleFlash
@onready var mage_visual: Node3D = $MedicVisual
@onready var col_shape: CollisionShape3D = $CollisionShape3D

var gravity := ProjectSettings.get_setting("physics/3d/default_gravity") as float
var attack_timer := 0.0
var health := 100
var dead := false
var current_weapon := "Gun"
var active_joypad := -1
var _cam_yaw := 0.0
var _cam_pitch := -0.28

var _bob_time := 0.0
var _muzzle_timer := 0.0
var _shake_amount := 0.0
var _shake_pitch := 0.0      # vertical camera kick from recoil
var _shake_yaw := 0.0        # horizontal scatter from recoil
var _base_fov := 76.0
var _gun_pose_timer := 0.0
var _gun_recoil_kick := 0.0
var _gun_recoil_y := 0.0     # upward weapon socket kick
var _gun_recoil_x := 0.0     # sideways weapon scatter
var _shoulder_recoil := 0.0  # procedural shoulder/arm bounce
var _shoot_visual_timer := 0.0
var _gun_aim_timer := 0.0
var _gun_target_yaw := 0.0
var _gun_shot_pending := false
var _auto_fire_held := false  # true while LMB held for auto-fire

# Audio
var _snd_shot: AudioStreamPlayer3D = null
var _snd_empty: AudioStreamPlayer3D = null

var _anim_player: AnimationPlayer = null
var _current_anim := ""
var _hit_anim_timer := 0.0

var _crouching := false
var _was_on_floor := true
var _aiming := false

var weapons := {
	"Punch": {"damage": 18, "range": 2.2, "cooldown": 0.32},
	"Sword": {"damage": 32, "range": 4.0, "cooldown": 0.42},
	"Axe": {"damage": 45, "range": 3.2, "cooldown": 0.68},
	"Gun": {"damage": 40, "range": 30.0, "cooldown": 0.20},
}


func _ready() -> void:
	add_to_group("player")
	health = max_health
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	pivot.set_as_top_level(true)
	pivot.global_position = global_position + Vector3(0.0, 1.0, 0.0)
	_cam_yaw = rotation.y
	pivot.rotation.y = _cam_yaw
	camera_pitch.rotation.x = _cam_pitch
	camera.position = Vector3(camera_side_offset, camera_height, camera_distance)
	camera.look_at(global_position + Vector3(0.0, camera_look_height, 0.0), Vector3.UP)
	muzzle_light.visible = false
	col_shape.shape = col_shape.shape.duplicate()
	gun_ray.add_exception(self)
	_set_weapon("Gun")
	_hide_hat_nodes(mage_visual)
	_setup_animations()
	_setup_audio()
	emit_signal("health_changed", health, max_health)


func _hide_hat_nodes(root: Node) -> void:
	for child in root.get_children():
		var node_name := child.name.to_lower()
		if "hat" in node_name or "hood" in node_name or "helm" in node_name or "cap" in node_name or "hair" in node_name:
			child.visible = false
		_hide_hat_nodes(child)


func _setup_animations() -> void:
	var move_src := ANIM_MOVE.instantiate()
	var general_src := ANIM_GENERAL.instantiate()

	var move_ap := _find_animation_player(move_src)
	var general_ap := _find_animation_player(general_src)

	if move_ap == null and general_ap == null:
		move_src.queue_free()
		general_src.queue_free()
		return

	_anim_player = AnimationPlayer.new()
	mage_visual.add_child(_anim_player)

	if move_ap:
		var move_libs := move_ap.get_animation_library_list()
		if move_libs.size() > 0:
			_anim_player.add_animation_library("move", move_ap.get_animation_library(move_libs[0]))

	if general_ap:
		var general_libs := general_ap.get_animation_library_list()
		if general_libs.size() > 0:
			_anim_player.add_animation_library("general", general_ap.get_animation_library(general_libs[0]))

	move_src.queue_free()
	general_src.queue_free()

	var loop_anims := [
		"move/Walking_A",
		"move/Walking_B",
		"move/Walking_C",
		"move/Running_A",
		"move/Running_B",
		"move/Jump_Idle",
		"general/Idle_A",
		"general/Idle_B",
		"general/Interact",
	]
	for anim_name in loop_anims:
		if _anim_player.has_animation(anim_name):
			_anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

	_play_anim("general/Idle_A")


func _setup_audio() -> void:
	_snd_shot = AudioStreamPlayer3D.new()
	_snd_shot.max_distance = 40.0
	_snd_shot.attenuation_model = AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC
	_snd_shot.bus = "master"
	add_child(_snd_shot)
	_snd_empty = AudioStreamPlayer3D.new()
	_snd_empty.max_distance = 5.0
	_snd_empty.bus = "master"
	add_child(_snd_empty)
	var shot_stream = load("res://sounds/placement-a.ogg")
	if shot_stream:
		_snd_shot.stream = shot_stream
	var click_stream = load("res://sounds/toggle.ogg")
	if click_stream:
		_snd_empty.stream = click_stream


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _play_anim(anim_name: String, blend: float = 0.2) -> void:
	if _anim_player == null:
		return
	if _current_anim == anim_name and _anim_player.is_playing():
		return
	if not _anim_player.has_animation(anim_name):
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, blend)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		active_joypad = event.device

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cam_yaw -= event.relative.x * mouse_sensitivity
		_cam_pitch = clamp(_cam_pitch - event.relative.y * mouse_sensitivity, -1.2, 0.3)

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton

	# Re-capture mouse on any click
	if mb.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# RIGHT CLICK — aim (auto-equips gun)
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			if current_weapon != "Gun":
				_set_weapon("Gun")
			_aiming = true
		else:
			_aiming = false

	# LEFT CLICK — shoot if aiming with gun, melee otherwise
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			if _aiming and current_weapon == "Gun":
				_auto_fire_held = true
				if attack_timer <= 0.0:
					_perform_attack()
			elif current_weapon != "Gun" and attack_timer <= 0.0:
				_perform_attack()
		else:
			_auto_fire_held = false


func _unhandled_input(event: InputEvent) -> void:
	if _action_pressed(event, "weapon_0"):
		_set_weapon("Punch")
	elif _action_pressed(event, "weapon_1"):
		_set_weapon("Sword")
	elif _action_pressed(event, "weapon_2"):
		_set_weapon("Axe")
	elif _action_pressed(event, "weapon_3"):
		_set_weapon("Gun")


func _physics_process(delta: float) -> void:
	if dead:
		return

	attack_timer = max(attack_timer - delta, 0.0)
	_muzzle_timer = max(_muzzle_timer - delta, 0.0)
	_gun_pose_timer = max(_gun_pose_timer - delta, 0.0)
	_gun_recoil_kick = move_toward(_gun_recoil_kick, 0.0, delta * 11.0)
	_gun_recoil_y    = move_toward(_gun_recoil_y,    0.0, delta * 9.0)
	_gun_recoil_x    = move_toward(_gun_recoil_x,    0.0, delta * 14.0)
	_shoulder_recoil = move_toward(_shoulder_recoil, 0.0, delta * 8.0)
	_shoot_visual_timer = max(_shoot_visual_timer - delta, 0.0)
	_gun_aim_timer = max(_gun_aim_timer - delta, 0.0)
	# Recover camera recoil pitch/yaw smoothly
	_shake_pitch = move_toward(_shake_pitch, 0.0, delta * 6.0)
	_shake_yaw   = move_toward(_shake_yaw,   0.0, delta * 8.0)
	_cam_pitch   = clamp(_cam_pitch + _shake_pitch * delta, -1.2, 0.3)
	_cam_yaw    += _shake_yaw * delta
	if _muzzle_timer <= 0.0:
		muzzle_light.visible = false

	# Auto-fire: keep shooting while LMB held
	if _auto_fire_held and current_weapon == "Gun" and _aiming and attack_timer <= 0.0 and not dead:
		_perform_attack()

	var prev_on_floor := _was_on_floor
	var on_floor_pre := is_on_floor()
	_crouching = (Input.is_physical_key_pressed(KEY_CTRL) or _action_active("crouch")) and on_floor_pre

	var cap := col_shape.shape as CapsuleShape3D
	if _crouching:
		cap.height = lerp(cap.height, 0.9, delta * 14.0)
		col_shape.position.y = lerp(col_shape.position.y, 0.85, delta * 14.0)
	else:
		cap.height = lerp(cap.height, 1.6, delta * 14.0)
		col_shape.position.y = lerp(col_shape.position.y, 1.2, delta * 14.0)

	var sprinting := not _crouching and (
		Input.is_physical_key_pressed(KEY_SHIFT)
		or _action_active("sprint")
		or (active_joypad >= 0 and Input.is_joy_button_pressed(active_joypad, JOY_BUTTON_LEFT_STICK))
	)

	var move_x := Input.get_axis("move_left", "move_right")
	var move_z := Input.get_axis("move_forward", "move_back")

	if active_joypad >= 0:
		var left_x := Input.get_joy_axis(active_joypad, JOY_AXIS_LEFT_X)
		var left_y := Input.get_joy_axis(active_joypad, JOY_AXIS_LEFT_Y)
		var right_x := Input.get_joy_axis(active_joypad, JOY_AXIS_RIGHT_X)
		var right_y := Input.get_joy_axis(active_joypad, JOY_AXIS_RIGHT_Y)
		if abs(left_x) > joystick_deadzone:
			move_x = left_x
		if abs(left_y) > joystick_deadzone:
			move_z = left_y
		if abs(right_x) > joystick_deadzone:
			_cam_yaw -= right_x * joystick_look_sensitivity * delta
		if abs(right_y) > joystick_deadzone:
			_cam_pitch = clamp(_cam_pitch - right_y * joystick_look_sensitivity * delta, -1.2, 0.3)

	var cam_forward := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw)).normalized()
	var cam_right := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw)).normalized()
	var wish_dir := cam_forward * (-move_z) + cam_right * move_x
	wish_dir.y = 0.0
	var wish_len := wish_dir.length()

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		if _action_just_pressed("jump") and not _crouching:
			velocity.y = sqrt(2.0 * gravity * jump_height)
		else:
			velocity.y = 0.0

	if wish_len > 0.1:
		wish_dir /= wish_len
		var top_speed := move_speed
		if sprinting:
			top_speed = run_speed
		elif _crouching:
			top_speed = crouch_speed
		var clamped_len := minf(wish_len, 1.0)
		var target_velocity := wish_dir * top_speed * clamped_len
		velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
		var target_angle := atan2(wish_dir.x, wish_dir.z)
		rotation.y = rotate_toward(rotation.y, target_angle, turn_speed * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	if _gun_aim_timer > 0.0:
		rotation.y = rotate_toward(rotation.y, _gun_target_yaw, turn_speed * 1.8 * delta)

	move_and_slide()

	var on_floor_now := is_on_floor()
	var just_landed := on_floor_now and not prev_on_floor
	_was_on_floor = on_floor_now

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_update_visual(delta, horiz_speed, sprinting, on_floor_now, just_landed)

	# FOV: narrow when aiming, widen when sprinting
	var target_fov := _base_fov - 10.0 if _aiming else _base_fov + (9.0 if sprinting and horiz_speed > 2.0 else 0.0)
	camera.fov = lerp(camera.fov, target_fov, delta * 10.0)

	_shake_amount = move_toward(_shake_amount, 0.0, delta * 9.0)
	var shake := sin(Time.get_ticks_msec() * 0.09) * _shake_amount

	var cam_height_value := 0.6 if _crouching else 1.0
	pivot.global_position = pivot.global_position.lerp(global_position + Vector3(0.0, cam_height_value, 0.0), delta * 14.0)
	pivot.rotation.y = _cam_yaw + shake
	camera_pitch.rotation.x = _cam_pitch
	# Zoom camera in when aiming: tighter over-shoulder
	var aim_dist := camera_distance * 0.62 if _aiming else camera_distance
	var aim_side := camera_side_offset * 0.35 if _aiming else camera_side_offset
	var desired_camera_local := Vector3(aim_side, camera_height, aim_dist)
	camera.position = camera.position.lerp(_get_safe_camera_local_position(desired_camera_local), delta * 10.0)
	camera.look_at(global_position + Vector3(0.0, camera_look_height, 0.0), Vector3.UP)
	_update_weapon_pose(delta, horiz_speed)


func _action_active(action_name: String) -> bool:
	return InputMap.has_action(action_name) and Input.is_action_pressed(action_name)


func _action_just_pressed(action_name: String) -> bool:
	return InputMap.has_action(action_name) and Input.is_action_just_pressed(action_name)


func _action_pressed(event: InputEvent, action_name: String) -> bool:
	return InputMap.has_action(action_name) and event.is_action_pressed(action_name)


func _get_safe_camera_local_position(desired_local: Vector3) -> Vector3:
	var desired_global := camera_pitch.to_global(desired_local)
	var origin := pivot.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, desired_global)
	var exclude_rids: Array[RID] = [get_rid()]
	for child in find_children("*", "PhysicsBody3D", true, false):
		exclude_rids.append((child as PhysicsBody3D).get_rid())
	query.exclude = exclude_rids
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return desired_local

	var hit_pos := hit["position"] as Vector3
	var back_dir := (origin - desired_global).normalized()
	var safe_global := hit_pos + back_dir * camera_collision_margin
	if origin.distance_to(safe_global) < 0.45:
		safe_global = origin.lerp(desired_global, 0.08)
	return camera_pitch.to_local(safe_global)


func _update_weapon_pose(delta: float, move_speed_now: float) -> void:
	var idle_position := Vector3(0.38, 1.15, -0.12)
	var idle_rotation := Vector3(-10.0, 95.0, 25.0)
	var walk_ratio := minf(move_speed_now / maxf(move_speed, 0.1), 1.0)
	var walk_bob := sin(_bob_time * 0.9) * walk_ratio * 0.035
	var aim_weight := 1.0 if (_aiming and current_weapon == "Gun") else maxf(_gun_pose_timer / 0.22, _gun_aim_timer / 0.12)
	var aim_raise := 0.36 if current_weapon == "Gun" and aim_weight > 0.0 else 0.0
	# Procedural recoil: push back+up, scatter sideways
	var recoil_offset  := Vector3(_gun_recoil_x * 0.06, _gun_recoil_y * 0.08 + 0.04 * _gun_recoil_kick, 0.18 * _gun_recoil_kick)
	var recoil_rotation := Vector3(-28.0 * _gun_recoil_kick, -6.0 * _gun_recoil_kick + _gun_recoil_x * 12.0, 8.0 * _gun_recoil_kick)
	# Shoulder bounce: tilt arm socket on Y (inward/outward swing)
	var shoulder_tilt := Vector3(-_shoulder_recoil * 8.0, _shoulder_recoil * 5.0, _shoulder_recoil * 12.0)
	var aim_pull     := Vector3(-0.08, 0.0, -0.28) * aim_weight
	var aim_rotation := Vector3(-14.0, -18.0, -10.0) * aim_weight

	var target_position := idle_position + Vector3(0.0, walk_bob + aim_raise, 0.0) + aim_pull + recoil_offset
	var target_rotation := idle_rotation + aim_rotation + recoil_rotation + shoulder_tilt

	weapon_socket.position = weapon_socket.position.lerp(target_position, delta * 14.0)
	weapon_socket.rotation_degrees = weapon_socket.rotation_degrees.lerp(target_rotation, delta * 16.0)


func _update_visual(delta: float, speed: float, sprinting: bool, on_floor: bool, just_landed: bool) -> void:
	_hit_anim_timer = maxf(_hit_anim_timer - delta, 0.0)

	if _anim_player != null:
		if just_landed and _hit_anim_timer <= 0.0:
			_hit_anim_timer = 0.35
			_current_anim = "move/Jump_Land"
			_anim_player.play("move/Jump_Land", 0.08)
		elif not on_floor and _hit_anim_timer <= 0.0:
			if velocity.y > 0.5:
				_play_anim("move/Jump_Start")
			else:
				_play_anim("move/Jump_Idle")
		elif _hit_anim_timer <= 0.0:
			if _aiming and current_weapon == "Gun":
				# Arm-forward "holding gun" pose
				_play_anim("general/Interact", 0.15)
			elif speed > run_speed * 0.65:
				_play_anim("move/Running_A")
			elif speed > 0.3:
				_play_anim("move/Walking_A")
			else:
				_play_anim("general/Idle_A")

		var lean := 0.0
		if on_floor and not _crouching:
			lean = (14.0 if sprinting else 5.0) if speed > 0.5 else 0.0
		mage_visual.rotation_degrees.x = lerp(mage_visual.rotation_degrees.x, lean, delta * 9.0)
		mage_visual.rotation_degrees.z = lerp(mage_visual.rotation_degrees.z, 0.0, delta * 8.0)

		var target_scale_y := 1.0 if _crouching else 1.55
		var target_pos_y := 0.15 if _crouching else 0.42
		mage_visual.scale.y = lerp(mage_visual.scale.y, target_scale_y, delta * 12.0)
		mage_visual.position.y = lerp(mage_visual.position.y, target_pos_y, delta * 12.0)
	else:
		if speed > 0.5:
			var freq := 13.0 if sprinting else 8.5
			var amp := 0.060 if sprinting else 0.032
			_bob_time += delta * freq
			mage_visual.position.y = 0.42 + sin(_bob_time) * amp
			mage_visual.rotation_degrees.z = sin(_bob_time * 0.5) * (2.8 if sprinting else 1.5)
			var move_lean := 14.0 if sprinting else 5.0
			mage_visual.rotation_degrees.x = lerp(mage_visual.rotation_degrees.x, move_lean, delta * 9.0)
		else:
			_bob_time += delta * 1.8
			mage_visual.position.y = lerp(mage_visual.position.y, 0.42 + sin(_bob_time) * 0.006, delta * 8.0)
			mage_visual.rotation_degrees.x = lerp(mage_visual.rotation_degrees.x, 0.0, delta * 8.0)
			mage_visual.rotation_degrees.z = lerp(mage_visual.rotation_degrees.z, 0.0, delta * 8.0)

	var shoot_weight := _shoot_visual_timer / 0.14
	var aim_weight := _gun_aim_timer / 0.12
	var shoot_body_tilt := -10.0 * shoot_weight
	var shoot_body_twist := 8.0 * shoot_weight
	var shoot_body_drop := -0.05 * shoot_weight
	var aim_body_tilt := -12.0 * aim_weight
	var aim_body_twist := 18.0 * aim_weight
	mage_visual.rotation_degrees.x += shoot_body_tilt + aim_body_tilt
	mage_visual.rotation_degrees.y = lerp(mage_visual.rotation_degrees.y, shoot_body_twist + aim_body_twist, delta * 16.0)
	mage_visual.position.y += shoot_body_drop


func _perform_attack() -> void:
	var weapon_data: Dictionary = weapons[current_weapon]
	if current_weapon == "Gun":
		if _gun_shot_pending:
			return
		_gun_shot_pending = true
		attack_timer = weapon_data["cooldown"]
		_shoot_gun(int(weapon_data["damage"]))
	else:
		attack_timer = weapon_data["cooldown"]
		# Play melee attack animation
		if _anim_player != null and _anim_player.has_animation("general/Hit_A"):
			_current_anim = "general/Hit_A"
			_anim_player.play("general/Hit_A", 0.08)
			_hit_anim_timer = 0.5
		_melee_attack(int(weapon_data["damage"]), float(weapon_data["range"]))


func _melee_attack(damage: int, range_val: float) -> void:
	var hit_any := false
	var forward := -global_transform.basis.z
	for node in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(node):
			continue
		var zombie := node as Node3D
		if zombie == null:
			continue
		var offset := zombie.global_position - global_position
		if offset.length() > range_val:
			continue
		if offset.normalized().dot(forward) < 0.15:
			continue
		if zombie.has_method("take_damage"):
			zombie.take_damage(damage)
			hit_any = true

	if hit_any:
		camera.h_offset = 0.07
		await get_tree().create_timer(0.05).timeout
		camera.h_offset = 0.0


func _find_gun_target() -> Node3D:
	var best_target: Node3D = null
	var best_score := INF
	var forward := -camera.global_transform.basis.z
	var shot_range := 30.0
	if current_weapon == "Gun" and weapons.has("Gun"):
		shot_range = float(weapons["Gun"].get("range", 30.0))
	for node in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(node):
			continue
		var zombie := node as Node3D
		if zombie == null:
			continue
		var offset := zombie.global_position - global_position
		var distance := offset.length()
		if distance > shot_range:
			continue
		var direction := offset.normalized()
		var facing_score := 1.0 - direction.dot(forward)
		if facing_score > 0.9:
			continue
		var score := distance + facing_score * 12.0
		if score < best_score:
			best_score = score
			best_target = zombie
	return best_target


func _shoot_gun(damage: int) -> void:
	var aim_target := _find_gun_target()
	var shot_range := 30.0
	if current_weapon == "Gun" and weapons.has("Gun"):
		shot_range = float(weapons["Gun"].get("range", 30.0))
	if aim_target != null:
		var target_offset := aim_target.global_position - global_position
		target_offset.y = 0.0
		if target_offset.length() > 0.1:
			_gun_target_yaw = atan2(target_offset.x, target_offset.z)
	else:
		_gun_target_yaw = _cam_yaw

	_gun_aim_timer = 0.12
	_gun_pose_timer = 0.22
	await get_tree().create_timer(0.09).timeout
	if dead:
		_gun_shot_pending = false
		return

	muzzle_light.visible = true
	muzzle_light.light_energy = 28.0
	muzzle_light.omni_range = 7.0
	_muzzle_timer = 0.06
	# Camera shake: horizontal rattle + upward pitch kick
	_shake_amount = 0.055
	_shake_pitch  = -2.8   # radians/s upward kick
	_shake_yaw    = (randf() - 0.5) * 1.2  # small horizontal scatter
	# Weapon recoil
	_gun_recoil_kick = 1.0
	_gun_recoil_y    = 1.0
	_gun_recoil_x    = (randf() - 0.5) * 2.0
	_shoulder_recoil = 1.0
	_shoot_visual_timer = 0.14
	# Play shoot animation
	if _anim_player != null and _anim_player.has_animation("general/Use_Item"):
		_current_anim = "general/Use_Item"
		_anim_player.play("general/Use_Item", 0.05)
		_hit_anim_timer = 0.45
	# Gunshot sound with pitch variation
	if _snd_shot != null and _snd_shot.stream != null:
		_snd_shot.pitch_scale = randf_range(0.88, 1.12)
		_snd_shot.play()

	# Cast the ray from the camera forward, excluding the player body AND any physics
	# bodies inside the player hierarchy (crossbow GLTF, etc.) so we never hit ourselves.
	var space_state := get_world_3d().direct_space_state
	var ray_from  := camera.global_position
	var ray_to    := camera.global_position + (-camera.global_transform.basis.z.normalized() * shot_range)
	var exclude_rids: Array[RID] = [get_rid()]
	for child in find_children("*", "PhysicsBody3D", true, false):
		exclude_rids.append((child as PhysicsBody3D).get_rid())
	var target_point: Vector3
	var hit_node = null
	if aim_target != null and is_instance_valid(aim_target):
		target_point = aim_target.global_position + Vector3(0.0, 1.1, 0.0)
		hit_node = aim_target
	else:
		var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		query.exclude = exclude_rids
		var ray_result := space_state.intersect_ray(query)
		if ray_result:
			target_point = ray_result["position"]
			hit_node     = ray_result["collider"]
		else:
			target_point = ray_to

	_spawn_bullet(muzzle_light.global_position, target_point, hit_node, damage)
	_spawn_muzzle_flash_mesh()
	# Recoil click sound (mechanical) slightly after shot
	if _snd_empty != null and _snd_empty.stream != null:
		var t := get_tree().create_timer(0.07)
		t.timeout.connect(func(): _snd_empty.pitch_scale = randf_range(1.2, 1.5); _snd_empty.play())

	camera.h_offset = 0.1
	await get_tree().create_timer(0.05).timeout
	camera.h_offset = 0.0
	_gun_shot_pending = false


func _spawn_bullet(from: Vector3, to: Vector3, hit_node: Object, damage: int) -> void:
	var tracer_root := Node3D.new()
	get_tree().root.add_child(tracer_root)
	tracer_root.global_position = from

	var dir := (to - from).normalized()
	var dist := from.distance_to(to)
	var travel_time: float = clamp(dist / 48.0, 0.035, 0.11)

	var tip := MeshInstance3D.new()
	var tip_mesh := SphereMesh.new()
	tip_mesh.radius = 0.12
	tip_mesh.height = 0.24
	tip.mesh = tip_mesh
	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = Color(1.0, 0.95, 0.7, 1.0)
	tip_mat.emission_enabled = true
	tip_mat.emission = Color(1.0, 0.85, 0.25, 1.0)
	tip_mat.emission_energy_multiplier = 14.0
	tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip.material_override = tip_mat
	tracer_root.add_child(tip)

	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.04
	beam_mesh.bottom_radius = 0.06
	beam_mesh.height = maxf(dist, 0.2)
	beam.mesh = beam_mesh
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.72, 0.18, 0.72)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(1.0, 0.55, 0.08, 1.0)
	beam_mat.emission_energy_multiplier = 10.0
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material_override = beam_mat
	tracer_root.add_child(beam)

	if dir.length() > 0.01:
		tracer_root.look_at(from + dir, Vector3.UP)
		tracer_root.rotation_degrees.x += 90.0
	beam.position = Vector3(0.0, dist * 0.5, 0.0)

	var tween := get_tree().create_tween()
	tween.tween_property(tracer_root, "global_position", to, travel_time)
	tween.parallel().tween_property(tip, "scale", Vector3(0.2, 0.2, 0.2), travel_time)
	tween.parallel().tween_property(beam, "scale", Vector3(1.0, 0.15, 1.0), travel_time)
	tween.tween_callback(func():
		var damage_receiver := _resolve_damage_receiver(hit_node)
		if damage_receiver != null and damage_receiver != self:
			damage_receiver.take_damage(damage)
		_spawn_hit_flash(to)
		tracer_root.queue_free()
	)


func _resolve_damage_receiver(hit_node: Object) -> Object:
	if hit_node == null or not is_instance_valid(hit_node):
		return null
	if hit_node.has_method("take_damage"):
		return hit_node
	if not (hit_node is Node):
		return null
	var current := (hit_node as Node).get_parent()
	while current != null:
		if current.has_method("take_damage"):
			return current
		current = current.get_parent()
	return null


func _spawn_muzzle_flash_mesh() -> void:
	# Ring flash
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.10
	ring_mesh.outer_radius = 0.28
	ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.95, 0.55, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.80, 0.15, 1.0)
	ring_mat.emission_energy_multiplier = 20.0
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_mat
	get_tree().root.add_child(ring)
	ring.global_position = muzzle_light.global_position
	ring.global_rotation = camera.global_rotation  # face camera
	# Core sphere burst
	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.18
	flash_mesh.height = 0.36
	flash.mesh = flash_mesh
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.96, 0.72, 0.95)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.82, 0.28, 1.0)
	flash_mat.emission_energy_multiplier = 22.0
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = flash_mat
	get_tree().root.add_child(flash)
	flash.global_position = muzzle_light.global_position
	# Animate both out
	var tw := get_tree().create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector3(2.2, 2.2, 2.2), 0.04)
	tw.tween_property(flash, "transparency", 1.0, 0.05)
	tw.tween_property(ring, "scale", Vector3(3.0, 3.0, 3.0), 0.06)
	tw.tween_property(ring, "transparency", 1.0, 0.06)
	tw.chain().tween_callback(func(): flash.queue_free(); ring.queue_free())


func _spawn_hit_flash(pos: Vector3) -> void:
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.70, 0.20, 1.0)
	flash.light_energy = 22.0
	flash.omni_range = 5.5
	flash.shadow_enabled = false
	get_tree().root.add_child(flash)
	flash.global_position = pos

	# Impact decal — flat glowing disc on the surface
	var decal := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.18
	disc_mesh.bottom_radius = 0.18
	disc_mesh.height = 0.01
	decal.mesh = disc_mesh
	var decal_mat := StandardMaterial3D.new()
	decal_mat.albedo_color = Color(0.08, 0.06, 0.04, 1.0)
	decal_mat.emission_enabled = true
	decal_mat.emission = Color(0.9, 0.4, 0.1, 1.0)
	decal_mat.emission_energy_multiplier = 3.0
	decal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decal.material_override = decal_mat
	get_tree().root.add_child(decal)
	decal.global_position = pos

	# Sparks (8 instead of 5, faster, more spread)
	for i in range(8):
		var spark := MeshInstance3D.new()
		var spark_mesh := SphereMesh.new()
		spark_mesh.radius = 0.06
		spark_mesh.height = 0.12
		spark.mesh = spark_mesh
		var spark_mat := StandardMaterial3D.new()
		spark_mat.albedo_color = Color(1.0, 0.85, 0.25, 1.0)
		spark_mat.emission_enabled = true
		spark_mat.emission = Color(1.0, 0.55, 0.05, 1.0)
		spark_mat.emission_energy_multiplier = 12.0
		spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark.material_override = spark_mat
		get_tree().root.add_child(spark)
		spark.global_position = pos
		var angle := (float(i) / 8.0) * TAU + randf() * 0.4
		var spread := 0.6 + randf() * 0.8
		var offset := Vector3(cos(angle) * spread, 0.3 + randf() * 0.9, sin(angle) * spread)
		var st := get_tree().create_tween()
		st.tween_property(spark, "global_position", pos + offset, 0.14)
		st.parallel().tween_property(spark, "scale", Vector3(0.1, 0.1, 0.1), 0.14)
		st.tween_callback(spark.queue_free)

	# Fade light + decal
	var ft := get_tree().create_tween()
	ft.set_parallel(true)
	ft.tween_property(flash, "light_energy", 0.0, 0.15)
	ft.tween_property(decal, "transparency", 1.0, 2.5)  # linger as scorch mark
	ft.chain().tween_callback(func(): flash.queue_free(); decal.queue_free())


func take_damage(amount: int) -> void:
	if dead:
		return

	health = max(health - amount, 0)
	emit_signal("health_changed", health, max_health)

	if health == 0:
		dead = true
		emit_signal("player_died")
		if _anim_player != null and _anim_player.has_animation("general/Death_A"):
			_current_anim = "general/Death_A"
			_anim_player.play("general/Death_A", 0.15)
	else:
		if _anim_player != null and _anim_player.has_animation("general/Hit_A"):
			_hit_anim_timer = 0.5
			_current_anim = "general/Hit_A"
			_anim_player.play("general/Hit_A", 0.1)


func get_health() -> int:
	return health


func get_weapon_name() -> String:
	return current_weapon


func _set_weapon(weapon_name: String) -> void:
	if not weapons.has(weapon_name):
		return

	current_weapon = weapon_name
	# Drop aim when switching away from gun
	if weapon_name != "Gun":
		_aiming = false
	sword_model.visible = weapon_name == "Sword"
	axe_model.visible = weapon_name == "Axe"
	gun_model.visible = weapon_name == "Gun"

	var weapon_data: Dictionary = weapons[weapon_name]
	emit_signal("weapon_changed", weapon_name, int(weapon_data["damage"]), float(weapon_data["range"]))
