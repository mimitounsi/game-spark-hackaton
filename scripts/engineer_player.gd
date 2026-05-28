extends "res://scripts/player_controller.gd"

const DAMAGE_STAIN_COLOR := Color(0.38, 0.08, 0.08, 0.0)

var _injury_meshes: Array[MeshInstance3D] = []
var _attack_pose_timer := 0.0
var _hurt_pose_timer := 0.0
var _tool_glow: OmniLight3D


func _ready() -> void:
	move_speed = 5.8
	run_speed = 8.8
	crouch_speed = 2.6
	backward_speed = 4.0
	acceleration = 13.0
	max_health = 120
	camera_distance = 7.0
	camera_height = 2.7
	camera_side_offset = 0.7
	camera_look_height = 1.35
	weapons = {
		"Gun": {"damage": 26, "range": 140.0, "cooldown": 0.16},
	}
	super._ready()
	_collect_injury_meshes(mage_visual)
	_setup_tool_visual()
	_set_weapon("Gun")
	sword_model.visible = false
	_update_damage_look()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not _aiming:
			_auto_fire_held = false
			return
	super._input(event)


func _unhandled_input(_event: InputEvent) -> void:
	pass


func _physics_process(delta: float) -> void:
	_attack_pose_timer = maxf(_attack_pose_timer - delta, 0.0)
	_hurt_pose_timer = maxf(_hurt_pose_timer - delta, 0.0)
	super._physics_process(delta)


func _perform_attack() -> void:
	_attack_pose_timer = 0.28
	_trigger_tool_flash()
	super._perform_attack()


func take_damage(amount: int) -> void:
	_hurt_pose_timer = 0.45
	super.take_damage(amount)
	_update_damage_look()


func get_weapon_name() -> String:
	return "Repair Gun"


func _update_visual(delta: float, speed: float, sprinting: bool, on_floor: bool, just_landed: bool) -> void:
	super._update_visual(delta, speed, sprinting, on_floor, just_landed)

	var health_ratio := float(get_health()) / float(max_health)
	var tired_slump := lerpf(2.0, 0.0, clampf(health_ratio, 0.0, 1.0))
	var hurt_kick := sin(_hurt_pose_timer * 18.0) * 1.4
	var attack_recoil := sin((1.0 - (_attack_pose_timer / 0.28)) * PI) * 22.0 if _attack_pose_timer > 0.0 else 0.0

	mage_visual.rotation_degrees.x = clampf(mage_visual.rotation_degrees.x + tired_slump + hurt_kick, -4.0, 14.0)
	mage_visual.rotation_degrees.z = clampf(mage_visual.rotation_degrees.z + hurt_kick * 0.06, -5.0, 5.0)
	weapon_socket.rotation_degrees.x -= attack_recoil * 0.52
	weapon_socket.rotation_degrees.z += attack_recoil * 0.18
	weapon_socket.position.y += attack_recoil * 0.0015
	weapon_socket.position.z += attack_recoil * 0.0028


func _setup_tool_visual() -> void:
	axe_model.visible = false
	gun_model.visible = true
	gun_model.scale = Vector3(1.18, 1.18, 1.18)
	gun_model.rotation_degrees = Vector3(-8.0, 12.0, -10.0)
	gun_model.position = Vector3(0.04, -0.02, -0.02)

	_tool_glow = OmniLight3D.new()
	gun_model.add_child(_tool_glow)
	_tool_glow.position = Vector3(0.0, 0.08, -0.34)
	_tool_glow.light_color = Color(1.0, 0.72, 0.24, 1.0)
	_tool_glow.light_energy = 0.0
	_tool_glow.omni_range = 3.2
	_tool_glow.shadow_enabled = false


func _trigger_tool_flash() -> void:
	if _tool_glow == null:
		return
	_tool_glow.light_energy = 2.2
	var tween := get_tree().create_tween()
	tween.tween_property(_tool_glow, "light_energy", 0.0, 0.18)


func _collect_injury_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_injury_meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_injury_meshes(child)


func _update_damage_look() -> void:
	var ratio := 1.0 - (float(get_health()) / float(max_health))
	for mesh in _injury_meshes:
		var overlay := mesh.material_overlay as StandardMaterial3D
		if overlay == null:
			overlay = StandardMaterial3D.new()
			overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			overlay.emission_enabled = true
			overlay.emission_energy_multiplier = 0.18
			mesh.material_overlay = overlay
		var stain := DAMAGE_STAIN_COLOR
		stain.a = clampf(ratio * 0.72, 0.0, 0.72)
		overlay.albedo_color = stain
		overlay.emission = Color(0.24 + ratio * 0.24, 0.04, 0.04, 1.0)
