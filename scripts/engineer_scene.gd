extends Node3D

const ENGINEER_PLAYER_SCENE := preload("res://scenes/engineer_player.tscn")
const ROBOT_ENEMY_SCENE := preload("res://scenes/engineer_robot_enemy.tscn")
const FOREST_ENEMY_SCENE := preload("res://scenes/forest_enemy.tscn")

const FOREST_TILE := preload("res://assets/forest/gltf/tiles/base/hex_grass.gltf")
const FOREST_TREE_A := preload("res://assets/forest/gltf/decoration/nature/trees_A_large.gltf")
const FOREST_TREE_B := preload("res://assets/forest/gltf/decoration/nature/trees_B_medium.gltf")
const LAB_TERRAIN := preload("res://assets/lab/gltf/terrain_low.gltf")
const LAB_MODULE_B := preload("res://assets/lab/gltf/basemodule_B.gltf")
const LAB_MODULE_C := preload("res://assets/lab/gltf/basemodule_C.gltf")
const LAB_TOWER := preload("res://assets/lab/gltf/structure_tall.gltf")
const LAB_TRUCK := preload("res://assets/lab/gltf/spacetruck_large.gltf")
const SOLAR_PANEL := preload("res://assets/lab/gltf/solarpanel.gltf")
const WIND_TURBINE := preload("res://assets/lab/gltf/windturbine_low.gltf")

@onready var outside_root: Node3D = $World/Outside
@onready var interior_root: Node3D = $World/Interior
@onready var props_root: Node3D = $World/Props
@onready var interactables_root: Node3D = $Interactables
@onready var player_spawn: Marker3D = $PlayerSpawn
@onready var lab_entrance_zone: Area3D = $LabEntranceZone
@onready var machine_zone: Area3D = $MachineZone
@onready var guide_beacon: Node3D = $GuideBeacon

@onready var objective_label: Label = $CanvasLayer/HUD/Panel/VBox/Objective
@onready var status_label: Label = $CanvasLayer/HUD/Panel/VBox/Status
@onready var inventory_label: Label = $CanvasLayer/HUD/Panel/VBox/Inventory
@onready var help_label: Label = $CanvasLayer/HUD/Panel/VBox/Help
@onready var overlay: ColorRect = $CanvasLayer/Overlay
@onready var overlay_title: Label = $CanvasLayer/Overlay/Center/Panel/VBox/Title
@onready var overlay_subtitle: Label = $CanvasLayer/Overlay/Center/Panel/VBox/Subtitle
@onready var minimap_camera: Camera3D = $CanvasLayer/MinimapPanel/SubViewportContainer/SubViewport/MinimapCamera
@onready var minimap_overlay: Control = $CanvasLayer/MinimapPanel/MarkerOverlay

const MINIMAP_WORLD_MIN := Vector2(-44.0, -48.0)
const MINIMAP_WORLD_MAX := Vector2(44.0, 138.0)
const MINIMAP_WORLD_CENTER := Vector3(0.0, 0.0, 45.0)
const MINIMAP_CAMERA_HEIGHT := 96.0
const MINIMAP_CAMERA_SIZE := 96.0
const MAIN_WIRE_TASK_ID := "wire_2"
var player: CharacterBody3D
var robot_enemy: CharacterBody3D
var mission_complete := false
var mission_failed := false
var lab_entered := false
var _entrance_transitioning := false
var remaining_robots := 0
var remaining_forest_enemies := 0
var wires_progress := 0
var cleaned_tasks := {}
var interactable_nodes := {}
var marker_positions := {}
var has_key := false
var has_tech_piece := false # This will be one of the 3 tools
var tech_tools_collected := 0
var key_spawned := false
var _overlay_ticket := 0
var _hint_cooldown := 0.0
var _task_touch_cooldown := 0.0
var _left_click_was_down := false
var _wire_puzzle_open := false
var _active_wire_task := ""
var _wire_selected_color := ""
var _wire_matched_colors := {}
var _wire_order: Array[String] = []

var wire_popup: ColorRect
var wire_popup_title: Label
var wire_popup_feedback: Label
var wire_board: Control
var _wire_left_points := {}
var _wire_right_points := {}
var _wire_drag_color := ""
var _wire_drag_position := Vector2.ZERO

var machine_core: MeshInstance3D
var machine_light: OmniLight3D
var machine_ring: MeshInstance3D
var machine_status_light: OmniLight3D

# Dead people revive system
var dead_people: Array[Node3D] = []
var _revive_consumed := false
const REVIVE_DIST := 3.0
const TOTAL_DEAD := 3


func _ready() -> void:
	_ensure_debug_state_for_direct_launch()
	_setup_entrance_zone()
	_build_world()
	_spawn_player()
	_spawn_forest_enemies()
	_spawn_dead_people()
	_build_wire_puzzle_ui()
	lab_entrance_zone.body_entered.connect(_on_lab_entrance_body_entered)
	machine_zone.body_entered.connect(_on_machine_body_entered)
	minimap_overlay.draw.connect(_draw_minimap_overlay)
	player.player_died.connect(_on_player_died)

	var subvp := minimap_camera.get_viewport() as SubViewport
	if subvp != null:
		subvp.world_3d = get_viewport().world_3d
	_setup_minimap_camera()

	_show_overlay(
		"PARTIE 3 — L'Ingénieur",
		"Nassim émerge de la forêt. Élimine les ennemis de la forêt, entre dans le laboratoire, survie au robot gardien, relie les câbles et redémarre la machine principale."
	)
	_hide_overlay_later(3.2)
	_update_hud()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart_level"):
		get_tree().reload_current_scene()

	_hint_cooldown = maxf(_hint_cooldown - delta, 0.0)
	_task_touch_cooldown = maxf(_task_touch_cooldown - delta, 0.0)
	_update_machine_fx()

	if player == null or not is_instance_valid(player):
		return

	_check_lab_entry_proximity()
	_check_wire_panel_proximity()
	_check_interactable_proximity()
	_check_dead_people_proximity()
	minimap_overlay.queue_redraw()
	_update_guide_beacon()
	_update_hud()


func _ensure_debug_state_for_direct_launch() -> void:
	if not OS.is_debug_build():
		return
	if GameState.convoy_passed_quiz:
		return

	GameState.saved_scientist = true
	GameState.saved_civilians = false
	GameState.treated_enemy = false
	GameState.doctor_resources = 8
	GameState.convoy_resources = 8
	GameState.enemy_pressure = 1
	GameState.convoy_passed_quiz = true
	GameState.soldier_quiz_score = 4


func _setup_minimap_camera() -> void:
	minimap_camera.global_position = MINIMAP_WORLD_CENTER + Vector3(0.0, MINIMAP_CAMERA_HEIGHT, 0.0)
	minimap_camera.rotation = Vector3(deg_to_rad(-90.0), 0.0, 0.0)
	minimap_camera.size = MINIMAP_CAMERA_SIZE


func _setup_entrance_zone() -> void:
	lab_entrance_zone.position = Vector3(0.0, 1.4, 14.6)
	var collision := lab_entrance_zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null:
		return
	var box := collision.shape as BoxShape3D
	if box == null:
		return
	box.size = Vector3(12.0, 4.2, 8.0)


func _build_world() -> void:
	_build_outside()
	_build_lab_shell()
	_build_wings()
	_build_machine_room()
	_build_tasks()


func _build_outside() -> void:
	var forest_scale := Vector3(8.0, 8.0, 8.0)
	for pos in [
		Vector3(0.0, 0.0, -24.0), Vector3(5.2, 0.0, -27.0), Vector3(-5.2, 0.0, -27.0),
		Vector3(0.0, 0.0, -18.0), Vector3(10.4, 0.0, -22.0), Vector3(-10.4, 0.0, -22.0),
		Vector3(0.0, 0.0, -12.0), Vector3(5.2, 0.0, -8.0), Vector3(-5.2, 0.0, -8.0),
		Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, 4.0),
	]:
		_place_scene(FOREST_TILE, outside_root, pos, forest_scale)

	for tree_pos in [
		Vector3(-22.0, 0.0, -24.0), Vector3(20.0, 0.0, -16.0), Vector3(-18.0, 0.0, -6.0),
		Vector3(24.0, 0.0, -2.0), Vector3(-26.0, 0.0, 10.0), Vector3(26.0, 0.0, 12.0),
	]:
		var tree_scene := FOREST_TREE_A if tree_pos.x < 0.0 else FOREST_TREE_B
		_place_scene(tree_scene, outside_root, tree_pos, Vector3(7.8, 7.8, 7.8))
		_create_blocker(tree_pos + Vector3(0.0, 2.0, 0.0), Vector3(3.2, 4.0, 3.2))

	_place_scene(LAB_TERRAIN, outside_root, Vector3(0.0, 0.0, 20.0), Vector3(8.0, 8.0, 8.0))
	_place_scene(LAB_MODULE_B, outside_root, Vector3(-16.0, 0.0, 28.0), Vector3(8.0, 8.0, 8.0))
	_place_scene(LAB_MODULE_C, outside_root, Vector3(16.0, 0.0, 28.0), Vector3(8.0, 8.0, 8.0))
	_place_scene(LAB_TOWER, outside_root, Vector3(24.0, 0.0, 38.0), Vector3(8.0, 8.0, 8.0))
	_place_scene(LAB_TRUCK, outside_root, Vector3(-28.0, 0.0, 10.0), Vector3(8.0, 8.0, 8.0), -18.0)
	_place_scene(SOLAR_PANEL, outside_root, Vector3(24.0, 0.0, 12.0), Vector3(8.0, 8.0, 8.0), 18.0)
	_place_scene(WIND_TURBINE, outside_root, Vector3(-28.0, 0.0, 30.0), Vector3(8.0, 8.0, 8.0))

	_create_static_box(props_root, Vector3(0.0, 0.06, -10.0), Vector3(10.0, 0.12, 36.0), Color(0.44, 0.4, 0.28, 1.0))
	_create_static_box(props_root, Vector3(0.0, 0.06, 6.0), Vector3(12.0, 0.12, 16.0), Color(0.48, 0.44, 0.3, 1.0))
	_build_lab_facade()

	for pos in [
		Vector3(-28.0, 1.8, 10.0), Vector3(24.0, 1.4, 12.0), Vector3(-28.0, 3.2, 30.0),
		Vector3(24.0, 4.6, 38.0), Vector3(-16.0, 2.8, 28.0), Vector3(16.0, 2.8, 28.0),
	]:
		var size := Vector3(8.0, 4.0, 12.0)
		if pos == Vector3(24.0, 1.4, 12.0):
			size = Vector3(7.0, 2.8, 7.0)
		elif pos == Vector3(-28.0, 3.2, 30.0):
			size = Vector3(4.8, 6.0, 4.8)
		elif pos == Vector3(24.0, 4.6, 38.0):
			size = Vector3(7.2, 9.2, 7.2)
		elif abs(pos.x) == 16.0:
			size = Vector3(12.0, 6.0, 12.0)
		_create_blocker(pos, size)

	for pos in [
		Vector3(-42.0, 2.0, 42.0),
		Vector3(42.0, 2.0, 42.0),
		Vector3(0.0, 2.0, -44.0),
		Vector3(0.0, 2.0, 140.0),
	]:
		var size := Vector3(2.0, 4.0, 184.0) if abs(pos.x) > 0.0 else Vector3(92.0, 4.0, 2.0)
		_create_blocker(pos, size)


func _build_lab_facade() -> void:
	_create_static_box(outside_root, Vector3(-13.5, 3.0, 16.0), Vector3(9.0, 6.0, 1.6), Color(0.52, 0.56, 0.62, 1.0))
	_create_static_box(outside_root, Vector3(13.5, 3.0, 16.0), Vector3(9.0, 6.0, 1.6), Color(0.52, 0.56, 0.62, 1.0))
	_create_static_box(outside_root, Vector3(0.0, 5.5, 16.0), Vector3(12.0, 1.0, 1.6), Color(0.62, 0.66, 0.72, 1.0))
	_create_static_box(outside_root, Vector3(0.0, 0.12, 14.0), Vector3(10.0, 0.24, 12.0), Color(0.3, 0.32, 0.36, 1.0))
	_create_static_box(outside_root, Vector3(-5.0, 2.9, 15.2), Vector3(0.52, 5.4, 0.48), Color(1.0, 0.82, 0.46, 0.9))
	_create_static_box(outside_root, Vector3(5.0, 2.9, 15.2), Vector3(0.52, 5.4, 0.48), Color(1.0, 0.82, 0.46, 0.9))
	_create_static_box(outside_root, Vector3(0.0, 5.2, 15.2), Vector3(8.8, 0.28, 0.6), Color(1.0, 0.92, 0.74, 0.92))

	var door_light := OmniLight3D.new()
	outside_root.add_child(door_light)
	door_light.position = Vector3(0.0, 4.6, 14.8)
	door_light.light_color = Color(1.0, 0.84, 0.48, 1.0)
	door_light.light_energy = 1.2
	door_light.omni_range = 13.0
	door_light.shadow_enabled = false


func _build_lab_shell() -> void:
	_create_static_box(interior_root, Vector3(0.0, 0.08, 72.0), Vector3(40.0, 0.16, 100.0), Color(0.1, 0.12, 0.14, 1.0)) # Darker floor
	_create_static_box(interior_root, Vector3(-20.0, 3.2, 72.0), Vector3(1.4, 6.4, 100.0), Color(0.2, 0.22, 0.25, 1.0)) # Structured walls
	_create_static_box(interior_root, Vector3(20.0, 3.2, 72.0), Vector3(1.4, 6.4, 100.0), Color(0.2, 0.22, 0.25, 1.0))
	_create_static_box(interior_root, Vector3(-14.0, 3.2, 22.0), Vector3(12.0, 6.4, 1.4), Color(0.2, 0.22, 0.25, 1.0))
	_create_static_box(interior_root, Vector3(14.0, 3.2, 22.0), Vector3(12.0, 6.4, 1.4), Color(0.2, 0.22, 0.25, 1.0))
	_create_static_box(interior_root, Vector3(0.0, 5.8, 22.0), Vector3(14.0, 1.2, 1.4), Color(0.3, 0.32, 0.35, 1.0))
	_create_static_box(interior_root, Vector3(0.0, 3.2, 122.0), Vector3(40.0, 6.4, 1.4), Color(0.2, 0.22, 0.25, 1.0))
	_create_static_box(interior_root, Vector3(-7.5, 3.2, 70.0), Vector3(1.1, 6.4, 74.0), Color(0.2, 0.25, 0.3, 1.0)) # Corridor walls
	_create_static_box(interior_root, Vector3(7.5, 3.2, 70.0), Vector3(1.1, 6.4, 74.0), Color(0.2, 0.25, 0.3, 1.0))
	
	# Aesthetic Floor Lines - Raised slightly to prevent flickering (Z-fighting)
	_create_static_box(interior_root, Vector3(0.0, 0.18, 72.0), Vector3(2.0, 0.02, 100.0), Color(0.2, 0.6, 1.0, 0.9)) # Glowing guide line

	for light_pos in [
		Vector3(0.0, 5.2, 30.0), Vector3(0.0, 5.2, 46.0), Vector3(0.0, 5.2, 62.0),
		Vector3(0.0, 5.2, 78.0), Vector3(0.0, 5.2, 94.0), Vector3(0.0, 5.2, 110.0),
	]:
		var light := OmniLight3D.new()
		interior_root.add_child(light)
		light.position = light_pos
		light.light_color = Color(0.82, 0.92, 1.0, 1.0)
		light.light_energy = 1.4
		light.omni_range = 18.0
		light.shadow_enabled = false


func _build_wings() -> void:
	# Structured Lab Props
	for z in [32.0, 36.0, 44.0, 48.0]:
		_create_lab_server(props_root, Vector3(-16.0, 0.0, z))
		_create_lab_server(props_root, Vector3(16.0, 0.0, z))
		
	# Wire Bay console
	_create_lab_console(props_root, Vector3(-12.0, 0.0, 68.0), 90.0)
	
	# Maintenance consoles
	_create_lab_console(props_root, Vector3(12.0, 0.0, 68.0), -90.0)
	_create_lab_console(props_root, Vector3(12.0, 0.0, 92.0), -90.0)

	_create_section_sign(interior_root, Vector3(0.0, 4.5, 30.0), "ENTRANCE HALL", Color(0.78, 0.94, 1.0, 1.0))
	_create_section_sign(interior_root, Vector3(-13.5, 4.0, 57.0), "WIRE BAY", Color(1.0, 0.84, 0.28, 1.0))
	_create_section_sign(interior_root, Vector3(13.5, 4.0, 57.0), "MAINTENANCE", Color(0.36, 1.0, 0.72, 1.0))


func _build_machine_room() -> void:
	machine_zone.position = Vector3(0.0, 1.2, 114.0)
	_create_static_box(interior_root, Vector3(0.0, 0.1, 110.0), Vector3(26.0, 0.2, 20.0), Color(0.12, 0.15, 0.2, 1.0))
	
	# Cooling tanks (Glass cylinders)
	for x in [-8.0, 8.0]:
		for z in [106.0, 118.0]:
			_create_cooling_tank(props_root, Vector3(x, 0.0, z))

	_create_section_sign(interior_root, Vector3(0.0, 4.4, 102.0), "CORE ROOM", Color(0.28, 1.0, 0.72, 1.0))
	_create_boring_machine()

	machine_core = MeshInstance3D.new()
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 1.4
	core_mesh.bottom_radius = 1.8
	core_mesh.height = 3.8
	machine_core.mesh = core_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.38, 0.16, 0.16, 0.96)
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.96, 0.24, 0.12, 1.0)
	core_mat.emission_energy_multiplier = 2.8
	core_mat.roughness = 0.2
	machine_core.material_override = core_mat
	machine_core.position = Vector3(0.0, 2.8, 114.0)
	props_root.add_child(machine_core)

	machine_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.0
	ring_mesh.outer_radius = 2.8
	machine_ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.78, 0.32, 0.18, 0.94)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.4, 0.14, 1.0)
	ring_mat.emission_energy_multiplier = 1.8
	ring_mat.roughness = 0.25
	machine_ring.material_override = ring_mat
	machine_ring.position = Vector3(0.0, 5.4, 114.0)
	machine_ring.rotation_degrees.x = 90.0
	props_root.add_child(machine_ring)

	machine_light = OmniLight3D.new()
	props_root.add_child(machine_light)
	machine_light.position = Vector3(0.0, 4.2, 114.0)
	machine_light.light_color = Color(1.0, 0.34, 0.18, 1.0)
	machine_light.light_energy = 2.0
	machine_light.omni_range = 12.0
	machine_light.shadow_enabled = false

	machine_status_light = OmniLight3D.new()
	props_root.add_child(machine_status_light)
	machine_status_light.position = Vector3(0.0, 6.8, 114.0)
	machine_status_light.light_color = Color(1.0, 0.16, 0.16, 1.0)
	machine_status_light.light_energy = 1.1
	machine_status_light.omni_range = 7.0
	machine_status_light.shadow_enabled = false


func _build_tasks() -> void:
	cleaned_tasks = {}

	_create_wire_task("wire_2", Vector3(0.0, 1.6, 70.0), Color(0.22, 0.92, 1.0, 1.0))
	_create_chest_task("chest_1", Vector3(-6.0, 0.5, 30.0))
	_create_tool_task("tool_entrance", Vector3(5.0, 0.6, 28.0))

	marker_positions = {
		"entrance": lab_entrance_zone.global_position,
		"machine": machine_zone.global_position,
		"wire_2": Vector3(0.0, 1.6, 70.0),
		"chest_1": Vector3(-6.0, 0.5, 30.0),
		"tool_entrance": Vector3(5.0, 0.6, 28.0),
	}


func _spawn_player() -> void:
	player = ENGINEER_PLAYER_SCENE.instantiate() as CharacterBody3D
	add_child(player)
	player.global_position = player_spawn.global_position
	player.rotation_degrees.y = 180.0
	
	# Fix camera clipping when close to walls
	var cam_search = player.find_child("*Camera*", true, false)
	if cam_search and cam_search is Camera3D:
		cam_search.near = 0.02


func _spawn_dead_people() -> void:
	# Placed in the forest/outdoor area before the lab entrance
	var positions := [
		Vector3(-10.0, 0.0, -14.0),
		Vector3(  8.0, 0.0,  -8.0),
		Vector3( -4.0, 0.0,   2.0),
	]
	for pos in positions:
		var person := _make_dead_person(pos)
		add_child(person)
		dead_people.append(person)


func _make_dead_person(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.set_meta("revived", false)

	# Body (lying flat)
	var mesh_inst := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.4
	mesh_inst.mesh = capsule
	mesh_inst.rotation_degrees = Vector3(90, 0, 0)  # lying on ground
	mesh_inst.position = Vector3(0, 0.28, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.55, 0.6, 1)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.1, 0.2, 1)
	mesh_inst.material_override = mat
	root.add_child(mesh_inst)

	# Glow
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.8, 0)
	light.light_color = Color(0.5, 0.7, 1.0, 1)
	light.omni_range = 3.5
	light.light_energy = 1.2
	root.add_child(light)

	# Floating label
	var lbl := Label3D.new()
	lbl.text = "😵 Mort — Appuie sur E"
	lbl.font_size = 32
	lbl.position = Vector3(0, 1.8, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.6, 0.8, 1.0, 1)
	root.add_child(lbl)

	return root


func _check_dead_people_proximity() -> void:
	if player == null or not is_instance_valid(player):
		return

	var near: Node3D = null
	for dp in dead_people:
		if not is_instance_valid(dp):
			continue
		if dp.get_meta("revived", false):
			continue
		if player.global_position.distance_to(dp.global_position) <= REVIVE_DIST:
			near = dp
			break

	if near != null:
		if Input.is_action_just_pressed("interact") and not _revive_consumed:
			_revive_consumed = true
			_revive_person(near)
	if not Input.is_action_pressed("interact"):
		_revive_consumed = false


func _revive_person(person: Node3D) -> void:
	if GameState.doctor_supplies_collected <= 0:
		_show_overlay("Pas de médicaments", "Tu n'as pas de médicaments. Soigne des malades dans la ville d'abord !")
		_hide_overlay_later(2.5)
		return

	GameState.doctor_supplies_collected -= 1
	person.set_meta("revived", true)

	# Stand the person up and change color to alive
	var mesh_inst := person.get_child(0) as MeshInstance3D
	if mesh_inst:
		mesh_inst.rotation_degrees = Vector3(0, 0, 0)  # stand up
		mesh_inst.position = Vector3(0, 0.7, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.3, 0.85, 0.4, 1)
		mat.emission_enabled = true
		mat.emission = Color(0.1, 0.5, 0.15, 1)
		mesh_inst.material_override = mat

	# Update floating label
	var lbl := person.get_child(2) as Label3D
	if lbl:
		lbl.text = "😄 Réveillé ! Merci !"
		lbl.modulate = Color(0.3, 1.0, 0.4, 1)

	_show_overlay("💉 Réveillé !", "Médicaments restants : %d" % GameState.doctor_supplies_collected)
	_hide_overlay_later(2.0)
	_update_hud()


func _spawn_forest_enemies() -> void:
	var positions := [
		Vector3(-8.0, 0.0, -20.0),
		Vector3( 8.0, 0.0, -18.0),
		Vector3(-6.0, 0.0,  -8.0),
		Vector3( 6.0, 0.0,  -6.0),
		Vector3( 0.0, 0.0,  -2.0),
	]
	for pos in positions:
		var enemy := FOREST_ENEMY_SCENE.instantiate() as CharacterBody3D
		add_child(enemy)
		enemy.global_position = pos
		if enemy.has_signal("died"):
			enemy.died.connect(_on_forest_enemy_died)
		remaining_forest_enemies += 1


func _on_forest_enemy_died(_points: int = 0) -> void:
	remaining_forest_enemies = max(remaining_forest_enemies - 1, 0)
	_update_hud()


func _spawn_robot_enemy() -> void:
	if robot_enemy != null and is_instance_valid(robot_enemy):
		return
	robot_enemy = ROBOT_ENEMY_SCENE.instantiate() as CharacterBody3D
	add_child(robot_enemy)
	robot_enemy.global_position = Vector3(0.0, 0.0, 49.0)
	robot_enemy.rotation_degrees.y = 180.0
	robot_enemy.died.connect(_on_robot_died)
	remaining_robots = 1


func _on_lab_entrance_body_entered(body: Node3D) -> void:
	if body != player:
		return
	_start_lab_entry_sequence()


func _check_lab_entry_proximity() -> void:
	if player == null or not is_instance_valid(player):
		return
	if lab_entered or mission_failed or _entrance_transitioning:
		return
	var pos := player.global_position
	if abs(pos.x) <= 6.8 and pos.z >= 10.5 and pos.z <= 16.8:
		_start_lab_entry_sequence()


func _check_interactable_proximity() -> void:
	if player == null or not is_instance_valid(player):
		return
	if mission_failed or mission_complete or not lab_entered or _task_touch_cooldown > 0.0:
		return

	# Key proximity
	if not has_key and not has_tech_piece and marker_positions.has("key_1"):
		if player.global_position.distance_to(marker_positions["key_1"]) <= 2.8:
			_task_touch_cooldown = 0.8
			_on_interactable_body_entered("key", "key_1", player)
			return

	# Chest proximity
	if has_key and not has_tech_piece and marker_positions.has("chest_1"):
		if player.global_position.distance_to(marker_positions["chest_1"]) <= 3.5:
			_task_touch_cooldown = 0.8
			_on_interactable_body_entered("chest", "chest_1", player)
			return

	# Tools proximity
	for task_id in marker_positions.keys():
		if task_id.begins_with("tool"):
			if player.global_position.distance_to(marker_positions[task_id]) <= 2.8:
				_task_touch_cooldown = 0.6
				_on_interactable_body_entered("tool", task_id, player)
				return


func _check_wire_panel_proximity() -> void:
	if player == null or not is_instance_valid(player):
		return
	if _wire_puzzle_open or mission_failed or mission_complete:
		return
	if remaining_robots > 0 or wires_progress >= 1:
		return
	if _task_touch_cooldown > 0.0:
		return

	var wire_id := _get_expected_wire_id()
	if wire_id.is_empty():
		return
	if not marker_positions.has(wire_id):
		return
	var wire_pos := marker_positions[wire_id] as Vector3
	if player.global_position.distance_to(wire_pos) <= 4.4:
		_task_touch_cooldown = 0.5
		_open_wire_puzzle(wire_id)


func _get_expected_wire_id() -> String:
	if wires_progress >= 1:
		return ""
	return MAIN_WIRE_TASK_ID


func _start_lab_entry_sequence() -> void:
	if player == null or not is_instance_valid(player):
		return
	if lab_entered or mission_failed or _entrance_transitioning:
		return
	_entrance_transitioning = true
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(player, "global_position", Vector3(0.0, 0.2, 24.5), 0.95)
	await tween.finished
	player.rotation_degrees.y = 180.0
	player.set_physics_process(true)
	player.set_process_input(true)
	player.set_process_unhandled_input(true)
	lab_entered = true
	_entrance_transitioning = false
	_spawn_robot_enemy()
	_show_overlay(
		"Mission 1 - Entrance Fight",
		"Nassim enters the lab. Move deeper inside: the security robot is waiting in the entrance hall."
	)
	_hide_overlay_later(2.4)


func _on_machine_body_entered(body: Node3D) -> void:
	if body != player or mission_failed or mission_complete:
		return
	if remaining_robots > 0:
		_show_short_hint("The security robot is still active.")
		return
	if wires_progress < 1:
		_show_short_hint("The wiring network is still disconnected.")
		return
	if tech_tools_collected < 3:
		_show_short_hint("You need all 3 technical tools to restart the machine (%d/3 found)." % tech_tools_collected)
		return
	_repair_machine()


func _on_interactable_body_entered(kind: String, item_id: String, body: Node3D) -> void:
	if body != player or mission_failed or mission_complete or not lab_entered:
		return

	match kind:
		"wire":
			if item_id == _get_expected_wire_id():
				_task_touch_cooldown = 0.5
				_open_wire_puzzle(item_id)
			else:
				_show_short_hint("Follow the wire order shown by the mission.")
		"chest":
			if not has_key:
				_show_short_hint("You need a key to open this chest. Find it first!")
			elif not marker_positions.has("chest_1_opening"): # Use a temporary marker to prevent double-trigger
				marker_positions["chest_1_opening"] = Vector3.ZERO
				_handle_chest_opening(item_id)
		"tool":
			_handle_tool_collection(item_id)
		"key":
			if not has_key and not has_tech_piece:
				has_key = true
				_show_overlay("Key Found", "You found the chest key! Go back to the entrance to open the chest.")
				_hide_overlay_later(2.5)
				_consume_interactable(item_id)
		_:
			pass


func _handle_wire_task(task_id: String) -> void:
	if remaining_robots > 0:
		_show_short_hint("Kill the entrance robot before touching the electrical relays.")
		return
	if wires_progress >= 1:
		return

	var expected_id := MAIN_WIRE_TASK_ID
	if task_id != expected_id:
		_show_short_hint("Use the main wire relay in the lab.")
		return

	var wire_pos := Vector3.ZERO
	if marker_positions.has(task_id):
		wire_pos = marker_positions[task_id]

	wires_progress = 1
	_consume_interactable(task_id)
	if wires_progress >= 1:
		_show_overlay(
			"Mission 2 Complete",
			"The main wire relay is reconnected. A key dropped here!"
		)
		_hide_overlay_later(2.0)
		if not key_spawned:
			key_spawned = true
			var key_pos := wire_pos + Vector3(0.0, -0.6, 1.5)
			_create_key_task("key_1", key_pos)
			marker_positions["key_1"] = key_pos


func _handle_chest_opening(chest_id: String) -> void:
	var chest_area := interactable_nodes.get(chest_id) as Area3D
	if chest_area == null: return

	# Lock interaction
	has_key = false

	var lid := chest_area.get_node_or_null("Lid") as Node3D
	if lid != null:
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_BACK)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(lid, "rotation_degrees:x", -110.0, 0.8)

	# Spawn technical tool inside
	var piece := Node3D.new()
	chest_area.add_child(piece)
	_add_tool_visual(piece)
	piece.position = Vector3(0.0, 0.6, 0.0)

	# Animate piece coming out
	var ptween := create_tween()
	ptween.set_parallel(true)
	ptween.tween_property(piece, "position:y", 2.4, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ptween.tween_property(piece, "rotation_degrees:y", 720.0, 1.2)
	ptween.tween_property(piece, "scale", Vector3.ONE * 1.5, 0.6).from(Vector3.ZERO)

	await ptween.finished

	tech_tools_collected += 1
	_show_overlay("Technical Tool Found", "Tool collected! (%d / 3)" % tech_tools_collected)
	_hide_overlay_later(3.0)

	# Final cleanup
	await get_tree().create_timer(1.2).timeout
	_consume_interactable(chest_id)


func _handle_tool_collection(tool_id: String) -> void:
	var area := interactable_nodes.get(tool_id) as Area3D
	if area == null: return

	var visual := area.get_child(area.get_child_count() - 2) # Get the tool visual group (last but one is light)
	if visual != null:
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(visual, "position:y", visual.position.y + 1.8, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(visual, "rotation_degrees:y", 360.0, 0.7)
		tween.tween_property(visual, "scale", Vector3.ZERO, 0.7).set_delay(0.2)

	tech_tools_collected += 1
	_show_overlay("Technical Tool Collected", "You found a required tool! (%d / 3)" % tech_tools_collected)
	_hide_overlay_later(2.5)

	await get_tree().create_timer(0.8).timeout
	_consume_interactable(tool_id)


func _consume_interactable(task_id: String) -> void:
	if interactable_nodes.has(task_id):
		var node := interactable_nodes[task_id] as Area3D
		if node != null:
			node.queue_free()
		interactable_nodes.erase(task_id)
	marker_positions.erase(task_id)


func _repair_machine() -> void:
	mission_complete = true
	GameState.engineer_win = true
	GameState.ending = _build_ending_text()

	var boring_machine := props_root.get_node_or_null("BoringMachine")
	if boring_machine != null:
		# Change red lights to green
		for child in boring_machine.get_children():
			if child is MeshInstance3D and child.material_override is StandardMaterial3D:
				var mat := child.material_override as StandardMaterial3D
				if mat.albedo_color.r > 0.8 and mat.albedo_color.g < 0.2: # Detect red lights
					mat.albedo_color = Color(0.0, 1.0, 0.0, 1.0)
					mat.emission = Color(0.0, 1.0, 0.0, 1.0)
					for subchild in child.get_children():
						if subchild is OmniLight3D:
							subchild.light_color = Color(0.0, 1.0, 0.0, 1.0)
							subchild.light_energy = 3.0
							
		# Change toxic runoff to clean blue
		var runoff := boring_machine.get_node_or_null("Runoff")
		if runoff and runoff is MeshInstance3D:
			var r_mat := runoff.material_override as StandardMaterial3D
			r_mat.albedo_color = Color(0.2, 0.6, 1.0, 0.8)
			r_mat.emission = Color(0.1, 0.3, 0.6, 1.0)

	if machine_status_light != null:
		machine_status_light.light_color = Color(0.22, 1.0, 0.62, 1.0)
		machine_status_light.light_energy = 1.5

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_overlay("Machine Restored", GameState.ending + "\n\nPress R to replay the mission.")


func _on_robot_died(_points: int) -> void:
	var drop_pos := Vector3.ZERO
	if robot_enemy != null:
		drop_pos = robot_enemy.global_position

	remaining_robots = 0
	robot_enemy = null
	_show_overlay(
		"Mission 1 Complete",
		"The entrance robot is destroyed. It dropped a technical tool! Mission 2: use WIRE 2."
	)
	_hide_overlay_later(2.5)

	if drop_pos != Vector3.ZERO:
		_create_tool_task("tool_robot", drop_pos + Vector3(0.0, 0.6, 0.0))
		marker_positions["tool_robot"] = drop_pos + Vector3(0.0, 0.6, 0.0)


func _on_player_died() -> void:
	mission_failed = true
	GameState.engineer_win = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_overlay("Engineer Down", "Nassim was overwhelmed inside the lab. Press R to restart part 3.")


func _build_ending_text() -> String:
	var resources := int(GameState.convoy_resources)
	if GameState.saved_scientist and resources >= 7:
		return "Best ending: the robot is neutralized, the lab systems are restored, and the cure machine reaches full production."
	if resources >= 4:
		return "Bittersweet ending: the lab is functional again, but the antidote line remains unstable and resource-starved."
	return "Hard ending: Nassim forces the machine back online after a brutal emergency repair. The cure works, but the lab barely survives."


func _update_machine_fx() -> void:
	if machine_core == null or machine_light == null or machine_ring == null:
		return
	var pulse := 0.92 + sin(Time.get_ticks_msec() * 0.005) * 0.12
	machine_core.scale = Vector3(1.0, pulse, 1.0)
	machine_ring.rotation_degrees.z += 0.45
	if mission_complete:
		machine_light.light_energy = 2.7 + sin(Time.get_ticks_msec() * 0.006) * 0.45
	else:
		machine_light.light_energy = 1.5 + sin(Time.get_ticks_msec() * 0.008) * 0.32


func _update_hud() -> void:
	if mission_failed:
		objective_label.text = "Mission échouée."
	elif mission_complete:
		objective_label.text = "La machine à guérison est en ligne !"
	elif remaining_forest_enemies > 0:
		objective_label.text = "Phase 1 — Forêt : Élimine les ennemis de la forêt (%d restants)." % remaining_forest_enemies
	elif not lab_entered:
		objective_label.text = "Phase 2 — Avance vers le laboratoire et entre par la porte principale."
	elif remaining_robots > 0:
		objective_label.text = "Phase 3 — Détruis le robot de sécurité dans le couloir d'entrée."
	elif wires_progress < 1:
		objective_label.text = "Phase 4 — Touche le CÂBLE 2 et résoudre le puzzle de couleurs."
	elif tech_tools_collected < 3:
		objective_label.text = "Phase 5 — Trouve les 3 outils techniques (%d/3 trouvés)." % tech_tools_collected
	else:
		objective_label.text = "Phase finale — Retourne à la machine principale et redémarre la guérison."

	var health_text := "--"
	var tool_text := "Repair Gun"
	if player != null and is_instance_valid(player):
		health_text = str(player.get_health())
		tool_text = player.get_weapon_name()
	status_label.text = "Vie: %s | Fournitures: %d/10 | Ennemis forêt: %d | Robots: %d" % [
		health_text,
		int(GameState.convoy_resources),
		remaining_forest_enemies,
		remaining_robots
	]

	var revived := dead_people.filter(func(dp): return is_instance_valid(dp) and dp.get_meta("revived", false)).size()

	inventory_label.text = "Lab missions:\n%s\n%s\n%s\n%s\n%s" % [
		"[x] Kill entrance robot" if remaining_robots == 0 and lab_entered else "[ ] Kill entrance robot",
		"[x] Solve WIRE 2 puzzle" if wires_progress >= 1 else "[ ] Solve WIRE 2 puzzle",
		"[x] Collected Tools (%d/3)" % tech_tools_collected if tech_tools_collected < 3 else "[x] Collected Tools (3/3)",
		"[x] Restart machine" if mission_complete else "[ ] Restart machine",
		"💊 Morts réveillés : %d / %d  (médicaments: %d)" % [revived, TOTAL_DEAD, GameState.doctor_supplies_collected]
	]

	help_label.text = "Move with arrows/WASD, jump with Space, run with Shift. Hold right click to aim, then left click to shoot. Touch the highlighted stations to perform tasks."
	if remaining_robots == 0 and wires_progress < 1 and not _wire_puzzle_open:
		help_label.text = "Move with arrows/WASD, jump with Space, run with Shift. Touch WIRE 2 to open the simple color-link puzzle."


func _update_guide_beacon() -> void:
	if guide_beacon == null:
		return
	if mission_complete or mission_failed:
		guide_beacon.visible = false
		return
	if not lab_entered:
		guide_beacon.visible = false
		return

	guide_beacon.visible = true
	guide_beacon.global_position = _get_current_target_position()
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.004) * 0.08
	guide_beacon.scale = Vector3.ONE * pulse
	var beam := guide_beacon.get_node_or_null("Beam") as MeshInstance3D
	var top_glow := guide_beacon.get_node_or_null("TopGlow") as MeshInstance3D
	var guide_light := guide_beacon.get_node_or_null("GuideLight") as OmniLight3D
	if beam != null and beam.material_override is StandardMaterial3D:
		var beam_mat := beam.material_override as StandardMaterial3D
		beam_mat.albedo_color = Color(1.0, 0.72, 0.28, 0.18)
		beam_mat.emission = Color(1.0, 0.68, 0.22, 1.0)
		beam.visible = false
	if top_glow != null and top_glow.material_override is StandardMaterial3D:
		var glow_mat := top_glow.material_override as StandardMaterial3D
		glow_mat.albedo_color = Color(1.0, 0.92, 0.7, 0.96)
		glow_mat.emission = Color(1.0, 0.84, 0.42, 1.0)
	if guide_light != null:
		guide_light.light_color = Color(1.0, 0.82, 0.42, 1.0)
		guide_light.light_energy = 0.65


func _get_current_target_position() -> Vector3:
	if not lab_entered:
		return marker_positions["entrance"]
	if remaining_robots > 0 and robot_enemy != null and is_instance_valid(robot_enemy):
		return robot_enemy.global_position
	if marker_positions.has("tool_robot") and not marker_positions.has("tool_robot_collected"):
		return marker_positions["tool_robot"]
	if wires_progress < 1:
		return marker_positions[MAIN_WIRE_TASK_ID]
	if not has_key and marker_positions.has("key_1"):
		return marker_positions["key_1"]
	if has_key and not marker_positions.has("chest_1_opened") and marker_positions.has("chest_1"):
		return marker_positions["chest_1"]
	if marker_positions.has("tool_entrance"):
		return marker_positions["tool_entrance"]
	return marker_positions["machine"]


func _draw_minimap_overlay() -> void:
	if player == null or not is_instance_valid(player):
		return

	var rect := minimap_overlay.get_rect()
	var player_pos := _world_to_minimap(player.global_position, rect)
	minimap_overlay.draw_circle(player_pos, 5.0, Color(0.25, 0.95, 1.0, 1.0))
	var facing := Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
	var arrow_tip := player_pos + facing * 12.0
	var perp := Vector2(-facing.y, facing.x)
	minimap_overlay.draw_colored_polygon(
		PackedVector2Array([
			arrow_tip,
			player_pos - facing * 4.0 + perp * 4.5,
			player_pos - facing * 4.0 - perp * 4.5
		]),
		Color(0.9, 1.0, 1.0, 0.95)
	)

	_draw_marker("entrance", Color(0.3, 0.72, 1.0, 0.9), rect)
	_draw_marker("machine", Color(1.0, 0.42, 0.22, 0.9), rect)

	if marker_positions.has(MAIN_WIRE_TASK_ID) and wires_progress < 1:
		_draw_marker(MAIN_WIRE_TASK_ID, Color(1.0, 0.88, 0.24, 0.95), rect)
	if marker_positions.has("chest_1") and tech_tools_collected < 3:
		_draw_marker("chest_1", Color(0.8, 0.5, 0.2, 0.95), rect)
	if marker_positions.has("key_1") and not has_key:
		_draw_marker("key_1", Color(1.0, 0.8, 0.0, 0.95), rect)
	if marker_positions.has("tool_entrance"):
		_draw_marker("tool_entrance", Color(0.2, 0.8, 1.0, 0.95), rect)
	if marker_positions.has("tool_robot"):
		_draw_marker("tool_robot", Color(0.2, 0.8, 1.0, 0.95), rect)

	if remaining_robots > 0 and robot_enemy != null and is_instance_valid(robot_enemy):
		minimap_overlay.draw_circle(_world_to_minimap(robot_enemy.global_position, rect), 5.0, Color(1.0, 0.2, 0.18, 0.98))


func _draw_marker(marker_key: String, color: Color, rect: Rect2) -> void:
	if not marker_positions.has(marker_key):
		return
	minimap_overlay.draw_circle(_world_to_minimap(marker_positions[marker_key], rect), 4.0, color)


func _world_to_minimap(world_pos: Vector3, rect: Rect2) -> Vector2:
	var margin := 12.0
	var usable_size := rect.size - Vector2.ONE * margin * 2.0
	var x_ratio := inverse_lerp(MINIMAP_WORLD_MIN.x, MINIMAP_WORLD_MAX.x, world_pos.x)
	var z_ratio := inverse_lerp(MINIMAP_WORLD_MIN.y, MINIMAP_WORLD_MAX.y, world_pos.z)
	var clamped := Vector2(clampf(x_ratio, 0.0, 1.0), clampf(z_ratio, 0.0, 1.0))
	return Vector2(
		margin + clamped.x * usable_size.x,
		margin + clamped.y * usable_size.y
	)




func _create_wire_task(task_id: String, target_position: Vector3, color: Color) -> void:
	var area := Area3D.new()
	interactables_root.add_child(area)
	area.position = target_position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.6, 3.0, 3.2)
	collision.shape = shape
	area.add_child(collision)

	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.2, 1.6, 0.5)
	body.mesh = body_mesh
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.22, 0.26, 1.0)
	body_mat.roughness = 0.82
	body.material_override = body_mat
	area.add_child(body)

	area.body_entered.connect(_on_interactable_body_entered.bind("wire", task_id))
	interactable_nodes[task_id] = area


func _create_chest_task(task_id: String, target_position: Vector3) -> void:
	var area := Area3D.new()
	interactables_root.add_child(area)
	area.position = target_position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.5, 2.0, 2.5)
	collision.shape = shape
	area.add_child(collision)

	# Main Body
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.6, 0.9, 1.1)
	body.mesh = body_mesh
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.32, 0.18, 0.12, 1.0) # Dark Wood
	body_mat.roughness = 0.85
	body.material_override = body_mat
	body.position.y = 0.45
	area.add_child(body)

	# Gold Trims (Corners)
	for trim_pos in [Vector3(-0.8, 0.45, 0.55), Vector3(0.8, 0.45, 0.55), Vector3(-0.8, 0.45, -0.55), Vector3(0.8, 0.45, -0.55)]:
		var trim := MeshInstance3D.new()
		var trim_mesh := BoxMesh.new()
		trim_mesh.size = Vector3(0.12, 0.92, 0.12)
		trim.mesh = trim_mesh
		var trim_mat := StandardMaterial3D.new()
		trim_mat.albedo_color = Color(1.0, 0.84, 0.0, 1.0) # Gold
		trim_mat.metallic = 1.0
		trim_mat.roughness = 0.2
		trim.material_override = trim_mat
		trim.position = trim_pos
		area.add_child(trim)

	# Lid Pivot for animation
	var lid_pivot := Node3D.new()
	lid_pivot.name = "Lid"
	lid_pivot.position = Vector3(0.0, 0.9, -0.55)
	area.add_child(lid_pivot)

	var lid := MeshInstance3D.new()
	var lid_mesh := CylinderMesh.new()
	lid_mesh.top_radius = 0.56
	lid_mesh.bottom_radius = 0.56
	lid_mesh.height = 1.62
	lid.mesh = lid_mesh
	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = Color(0.4, 0.22, 0.15, 1.0) # Lighter Wood
	lid_mat.roughness = 0.8
	lid.material_override = lid_mat
	lid.position = Vector3(0.0, 0.0, 0.55)
	lid.rotation_degrees.z = 90
	lid_pivot.add_child(lid)

	# Gold Lock
	var lock := MeshInstance3D.new()
	var lock_mesh := BoxMesh.new()
	lock_mesh.size = Vector3(0.24, 0.32, 0.12)
	lock.mesh = lock_mesh
	var lock_mat := StandardMaterial3D.new()
	lock_mat.albedo_color = Color(1.0, 0.9, 0.2, 1.0) # Bright Gold
	lock_mat.metallic = 1.0
	lock_mat.emission_enabled = true
	lock_mat.emission = Color(1.0, 0.8, 0.0, 1.0)
	lock_mat.emission_energy_multiplier = 0.4
	lock.material_override = lock_mat
	lock.position = Vector3(0.0, 0.75, 0.58)
	area.add_child(lock)

	area.body_entered.connect(_on_interactable_body_entered.bind("chest", task_id))
	interactable_nodes[task_id] = area


func _create_tool_task(task_id: String, target_position: Vector3) -> void:
	var area := Area3D.new()
	interactables_root.add_child(area)
	area.position = target_position
	area.collision_layer = 0
	area.collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.6
	collision.shape = shape
	area.add_child(collision)

	_add_tool_visual(area)

	area.body_entered.connect(_on_interactable_body_entered.bind("tool", task_id))
	interactable_nodes[task_id] = area


func _add_tool_visual(target_node: Node3D) -> void:
	# High-tech Tool Visual (Wrench-like)
	var tool_group := Node3D.new()
	target_node.add_child(tool_group)
	tool_group.position.y = 0.6

	var handle := MeshInstance3D.new()
	var handle_mesh := CylinderMesh.new()
	handle_mesh.top_radius = 0.04
	handle_mesh.bottom_radius = 0.04
	handle_mesh.height = 0.5
	handle.mesh = handle_mesh
	var tool_mat := StandardMaterial3D.new()
	tool_mat.albedo_color = Color(0.5, 0.8, 1.0, 1.0) # Technical Cyan
	tool_mat.metallic = 1.0
	tool_mat.roughness = 0.2
	tool_mat.emission_enabled = true
	tool_mat.emission = Color(0.1, 0.4, 0.6, 1.0)
	handle.material_override = tool_mat
	handle.rotation_degrees.z = 90
	tool_group.add_child(handle)

	var head := MeshInstance3D.new()
	var head_mesh := TorusMesh.new()
	head_mesh.inner_radius = 0.06
	head_mesh.outer_radius = 0.16
	head.mesh = head_mesh
	head.material_override = tool_mat
	head.position.x = 0.25
	head.rotation_degrees.x = 90
	tool_group.add_child(head)

	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.08
	core_mesh.height = 0.16
	core.mesh = core_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.2, 0.9, 1.0, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.2, 0.9, 1.0, 1.0)
	core_mat.emission_energy_multiplier = 3.0
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.material_override = core_mat
	core.position.x = -0.25
	tool_group.add_child(core)

	var light := OmniLight3D.new()
	target_node.add_child(light)
	light.light_color = Color(0.2, 0.9, 1.0, 1.0)
	light.light_energy = 1.8
	light.position.y = 0.6
	light.omni_range = 4.5


func _create_key_task(task_id: String, target_position: Vector3) -> void:
	var area := Area3D.new()
	interactables_root.add_child(area)
	area.position = target_position
	area.collision_layer = 0
	area.collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.5
	collision.shape = shape
	area.add_child(collision)

	# Key Head (Ring)
	var head := MeshInstance3D.new()
	var head_mesh := TorusMesh.new()
	head_mesh.inner_radius = 0.12
	head_mesh.outer_radius = 0.28
	head.mesh = head_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.8, 0.0, 1.0)
	mat.metallic = 1.0
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.0, 1.0)
	mat.emission_energy_multiplier = 1.4
	head.material_override = mat
	head.position.y = 1.2
	head.rotation_degrees.x = 90
	area.add_child(head)

	# Key Shaft
	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.04
	shaft_mesh.bottom_radius = 0.04
	shaft_mesh.height = 0.6
	shaft.mesh = shaft_mesh
	shaft.material_override = mat
	shaft.position = Vector3(0.0, 0.8, 0.0)
	area.add_child(shaft)

	# Key Teeth
	var teeth := MeshInstance3D.new()
	var teeth_mesh := BoxMesh.new()
	teeth_mesh.size = Vector3(0.18, 0.12, 0.06)
	teeth.mesh = teeth_mesh
	teeth.material_override = mat
	teeth.position = Vector3(0.1, 0.6, 0.0)
	area.add_child(teeth)

	var light := OmniLight3D.new()
	area.add_child(light)
	light.light_color = Color(1.0, 0.8, 0.0, 1.0)
	light.light_energy = 1.5
	light.position.y = 1.0
	light.omni_range = 4.5
	light.shadow_enabled = false

	area.body_entered.connect(_on_interactable_body_entered.bind("key", task_id))
	interactable_nodes[task_id] = area


func _place_scene(scene: PackedScene, parent: Node3D, target_position: Vector3, scale_value: Vector3, rotation_y_degrees := 0.0) -> void:
	var instance := scene.instantiate() as Node3D
	parent.add_child(instance)
	instance.position = target_position
	instance.scale = scale_value
	instance.rotation_degrees.y = rotation_y_degrees


func _create_static_box(parent: Node3D, target_position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = target_position

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var collision_size := size
	if size.y >= 1.0:
		collision_size.x += 0.32
		collision_size.z += 0.32
	elif size.y >= 0.5:
		collision_size.x += 0.16
		collision_size.z += 0.16
	shape.size = collision_size
	collision.shape = shape
	body.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	if color.a <= 0.01:
		mesh_instance.visible = false
	else:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	return mesh_instance


func _create_section_sign(parent: Node3D, target_position: Vector3, text: String, color: Color) -> void:
	var sign := Label3D.new()
	parent.add_child(sign)
	sign.position = target_position
	sign.text = text
	sign.font_size = 44
	sign.modulate = color
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.no_depth_test = false
	sign.outline_modulate = Color(0.04, 0.06, 0.08, 0.96)
	sign.outline_size = 8
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _create_blocker(target_position: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = target_position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)


func _show_overlay(title: String, subtitle: String) -> void:
	overlay.visible = true
	overlay_title.text = title
	overlay_subtitle.text = subtitle


func _hide_overlay_later(delay: float) -> void:
	_overlay_ticket += 1
	var ticket := _overlay_ticket
	_hide_overlay_task(ticket, delay)


func _hide_overlay_task(ticket: int, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if ticket == _overlay_ticket and not mission_complete and not mission_failed:
		overlay.visible = false


func _show_short_hint(text: String) -> void:
	if _hint_cooldown > 0.0:
		return
	_hint_cooldown = 1.4
	_show_overlay("Lab System", text)
	_hide_overlay_later(1.0)


func _build_wire_puzzle_ui() -> void:
	wire_popup = ColorRect.new()
	$CanvasLayer.add_child(wire_popup)
	wire_popup.visible = false
	wire_popup.anchors_preset = Control.PRESET_FULL_RECT
	wire_popup.color = Color(0.02, 0.03, 0.04, 0.78)
	wire_popup.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	wire_popup.add_child(center)
	center.anchors_preset = Control.PRESET_FULL_RECT

	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.custom_minimum_size = Vector2(640.0, 420.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.07, 0.08, 0.96)
	panel_style.corner_radius_top_left = 18
	panel_style.corner_radius_top_right = 18
	panel_style.corner_radius_bottom_left = 18
	panel_style.corner_radius_bottom_right = 18
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.86, 0.9, 0.84, 0.7)
	panel.add_theme_stylebox_override("panel", panel_style)

	var root := VBoxContainer.new()
	panel.add_child(root)
	root.add_theme_constant_override("separation", 14)

	wire_popup_title = Label.new()
	root.add_child(wire_popup_title)
	wire_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wire_popup_title.add_theme_font_size_override("font_size", 26)
	wire_popup_title.add_theme_constant_override("outline_size", 5)
	wire_popup_title.text = "Wire Puzzle"

	var subtitle := Label.new()
	root.add_child(subtitle)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_constant_override("outline_size", 4)
	subtitle.text = "Match each wire color on the left to the same color on the right."

	wire_popup_feedback = Label.new()
	root.add_child(wire_popup_feedback)
	wire_popup_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wire_popup_feedback.add_theme_font_size_override("font_size", 15)
	wire_popup_feedback.add_theme_constant_override("outline_size", 4)
	wire_popup_feedback.text = "Drag each colored wire to the same color on the right."

	wire_board = Control.new()
	root.add_child(wire_board)
	wire_board.custom_minimum_size = Vector2(520.0, 250.0)
	wire_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wire_board.mouse_filter = Control.MOUSE_FILTER_STOP
	wire_board.draw.connect(_draw_wire_board)
	wire_board.gui_input.connect(_on_wire_board_gui_input)

	var board_style := StyleBoxFlat.new()
	board_style.bg_color = Color(0.08, 0.09, 0.1, 1.0)
	board_style.corner_radius_top_left = 10
	board_style.corner_radius_top_right = 10
	board_style.corner_radius_bottom_left = 10
	board_style.corner_radius_bottom_right = 10
	board_style.border_width_left = 2
	board_style.border_width_top = 2
	board_style.border_width_right = 2
	board_style.border_width_bottom = 2
	board_style.border_color = Color(0.16, 0.18, 0.2, 1.0)
	wire_board.add_theme_stylebox_override("panel", board_style)

	var close_button := Button.new()
	root.add_child(close_button)
	close_button.text = "Close"
	close_button.custom_minimum_size = Vector2(0.0, 46.0)
	close_button.pressed.connect(_close_wire_puzzle.bind(false))


func _open_wire_puzzle(task_id: String) -> void:
	if _wire_puzzle_open:
		return
	_wire_puzzle_open = true
	_active_wire_task = task_id
	_wire_selected_color = ""
	_wire_matched_colors.clear()
	_wire_order = ["amber", "cyan", "yellow"]
	_wire_order.shuffle()
	_wire_drag_color = ""
	_wire_drag_position = Vector2.ZERO
	_build_wire_board_points()

	wire_popup_title.text = "WIRE 2 Relay"
	wire_popup_feedback.text = "Drag each colored cable to the matching socket."
	wire_popup.visible = true
	wire_board.queue_redraw()

	_set_player_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_wire_puzzle(success: bool) -> void:
	if not _wire_puzzle_open:
		return
	wire_popup.visible = false
	_wire_puzzle_open = false
	_wire_selected_color = ""
	_wire_matched_colors.clear()
	_wire_drag_color = ""
	_task_touch_cooldown = 0.6
	_set_player_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if success:
		_handle_wire_task(_active_wire_task)
	_active_wire_task = ""

func _build_wire_board_points() -> void:
	_wire_left_points.clear()
	_wire_right_points.clear()
	var y_positions := [56.0, 124.0, 192.0]
	var left_colors := ["amber", "cyan", "yellow"]
	for i in range(left_colors.size()):
		_wire_left_points[left_colors[i]] = Vector2(86.0, y_positions[i])
	for i in range(_wire_order.size()):
		_wire_right_points[_wire_order[i]] = Vector2(434.0, y_positions[i])


func _draw_wire_board() -> void:
	if wire_board == null:
		return
	var rect := wire_board.get_rect()
	wire_board.draw_rect(Rect2(Vector2.ZERO, rect.size), Color(0.08, 0.09, 0.1, 1.0), true)
	wire_board.draw_rect(Rect2(Vector2(20.0, 20.0), rect.size - Vector2(40.0, 40.0)), Color(0.12, 0.13, 0.14, 1.0), true)

	for color_id in _wire_left_points.keys():
		var left_point := _wire_left_points[color_id] as Vector2
		var right_point := _wire_right_points.get(color_id, Vector2.ZERO) as Vector2
		var color := _get_wire_color(color_id)
		if _wire_matched_colors.has(color_id):
			_draw_wire_cable(left_point, right_point, color)
		elif _wire_drag_color == color_id:
			_draw_wire_cable(left_point, _wire_drag_position, color)
		_draw_wire_socket(left_point, color, _wire_drag_color == color_id or _wire_matched_colors.has(color_id))

	for color_id in _wire_right_points.keys():
		var point := _wire_right_points[color_id] as Vector2
		var color := _get_wire_color(color_id)
		_draw_wire_socket(point, color, _wire_matched_colors.has(color_id))


func _draw_wire_socket(point: Vector2, color: Color, active: bool) -> void:
	var outer := 18.0 if active else 15.0
	wire_board.draw_circle(point, outer, Color(0.1, 0.1, 0.12, 1.0))
	wire_board.draw_circle(point, outer - 4.0, color)
	wire_board.draw_circle(point, 6.0, Color(0.96, 0.96, 0.98, 1.0))


func _draw_wire_cable(from_point: Vector2, to_point: Vector2, color: Color) -> void:
	var control_offset := (to_point.x - from_point.x) * 0.35
	var p1 := from_point
	var p2 := from_point + Vector2(control_offset, 0.0)
	var p3 := to_point - Vector2(control_offset, 0.0)
	var p4 := to_point
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(25):
		var t := float(i) / 24.0
		points.append(_bezier_point(p1, p2, p3, p4, t))
		colors.append(color)
	wire_board.draw_polyline_colors(points, colors, 10.0, true)


func _bezier_point(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2, t: float) -> Vector2:
	var omt := 1.0 - t
	return omt * omt * omt * p1 + 3.0 * omt * omt * t * p2 + 3.0 * omt * t * t * p3 + t * t * t * p4


func _on_wire_board_gui_input(event: InputEvent) -> void:
	if not _wire_puzzle_open:
		return
	if event is InputEventMouseMotion:
		_wire_drag_position = (event as InputEventMouseMotion).position
		if not _wire_drag_color.is_empty():
			wire_board.queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		for color_id in _wire_left_points.keys():
			if _wire_matched_colors.has(color_id):
				continue
			var point := _wire_left_points[color_id] as Vector2
			if point.distance_to(mb.position) <= 24.0:
				_wire_drag_color = color_id
				_wire_drag_position = mb.position
				wire_popup_feedback.text = "Connect %s to the matching socket." % _get_wire_color_name(color_id)
				wire_board.queue_redraw()
				return
	else:
		if _wire_drag_color.is_empty():
			return
		var matched := false
		for color_id in _wire_right_points.keys():
			var point := _wire_right_points[color_id] as Vector2
			if point.distance_to(mb.position) > 24.0:
				continue
			if color_id == _wire_drag_color:
				_wire_matched_colors[color_id] = true
				wire_popup_feedback.text = "%s connected." % _get_wire_color_name(color_id)
				matched = true
				if _wire_matched_colors.size() >= 3:
					wire_popup_feedback.text = "Relay fixed."
					_wire_drag_color = ""
					wire_board.queue_redraw()
					_close_wire_puzzle(true)
					return
			else:
				wire_popup_feedback.text = "Wrong socket. Match the same color."
			break
		_wire_drag_color = ""
		if not matched and _wire_matched_colors.size() < 3:
			wire_popup_feedback.text = "Drag a cable to the matching color socket."
		wire_board.queue_redraw()


func _get_wire_color(color_id: String) -> Color:
	match color_id:
		"amber":
			return Color(1.0, 0.64, 0.24, 1.0)
		"cyan":
			return Color(0.24, 0.92, 1.0, 1.0)
		"yellow":
			return Color(1.0, 0.92, 0.34, 1.0)
		_:
			return Color(1.0, 1.0, 1.0, 1.0)


func _get_wire_color_name(color_id: String) -> String:
	match color_id:
		"amber":
			return "AMBER"
		"cyan":
			return "CYAN"
		"yellow":
			return "YELLOW"
		_:
			return color_id.to_upper()


func _set_player_controls_enabled(enabled: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.velocity = Vector3.ZERO
	player.set_physics_process(enabled)
	player.set_process_input(enabled)
	player.set_process_unhandled_input(enabled)
func _create_lab_server(parent: Node, target_position: Vector3) -> void:
	var base := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.4, 3.6, 1.0)
	base.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.13, 0.15, 1.0)
	mat.metallic = 0.9
	mat.roughness = 0.2
	base.material_override = mat
	base.position = target_position + Vector3(0.0, 1.8, 0.0)
	parent.add_child(base)
	
	# Glow panels
	for i in range(10):
		var led := MeshInstance3D.new()
		var led_m := BoxMesh.new()
		led_m.size = Vector3(0.6, 0.06, 0.04)
		led.mesh = led_m
		var led_mat := StandardMaterial3D.new()
		var color := Color(0.2, 0.8, 1.0, 1.0) if i % 3 != 0 else Color(1.0, 0.4, 0.1, 1.0)
		led_mat.albedo_color = color
		led_mat.emission_enabled = true
		led_mat.emission = color
		led_mat.emission_energy_multiplier = 1.5
		led.material_override = led_mat
		led.position = Vector3(0.0, -1.4 + i * 0.32, 0.51)
		base.add_child(led)


func _create_lab_console(parent: Node, target_position: Vector3, rotation_y: float) -> void:
	var base := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 1.1, 0.8)
	base.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.22, 0.24, 1.0)
	base.material_override = mat
	base.position = target_position + Vector3(0.0, 0.55, 0.0)
	base.rotation_degrees.y = rotation_y
	parent.add_child(base)
	
	var screen := MeshInstance3D.new()
	var s_mesh := BoxMesh.new()
	s_mesh.size = Vector3(0.9, 0.6, 0.05)
	screen.mesh = s_mesh
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.1, 0.4, 0.6, 1.0)
	s_mat.emission_enabled = true
	s_mat.emission = Color(0.1, 0.4, 0.6, 1.0)
	screen.material_override = s_mat
	screen.position = Vector3(0.0, 0.8, -0.2)
	screen.rotation_degrees.x = -30
	base.add_child(screen)


func _create_cooling_tank(parent: Node, target_position: Vector3) -> void:
	var tank := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 4.0
	tank.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.8, 1.0, 0.3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.5
	mat.roughness = 0.1
	tank.material_override = mat
	tank.position = target_position + Vector3(0.0, 2.0, 0.0)
	parent.add_child(tank)
	
	var core := MeshInstance3D.new()
	var c_mesh := CylinderMesh.new()
	c_mesh.top_radius = 0.4
	c_mesh.bottom_radius = 0.4
	c_mesh.height = 3.6
	core.mesh = c_mesh
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color(0.2, 1.0, 0.8, 1.0)
	c_mat.emission_enabled = true
	c_mat.emission = Color(0.2, 1.0, 0.8, 1.0)
	c_mat.emission_energy_multiplier = 2.0
	core.material_override = c_mat
	tank.add_child(core)


func _create_boring_machine() -> void:
	var machine_root := Node3D.new()
	machine_root.name = "BoringMachine"
	props_root.add_child(machine_root)
	machine_root.position = Vector3(0.0, 0.0, 114.0)

	# Main horizontal body (Rusted cylinder)
	var body := MeshInstance3D.new()
	var body_m := CylinderMesh.new()
	body_m.top_radius = 2.8
	body_m.bottom_radius = 2.8
	body_m.height = 8.0
	body.mesh = body_m
	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.25, 0.16, 0.12, 1.0) # Rusted brown
	rust_mat.metallic = 0.5
	rust_mat.roughness = 0.9
	body.material_override = rust_mat
	body.rotation_degrees.x = 90
	body.position.y = 2.8
	machine_root.add_child(body)
	
	# Front Drill Head
	var drill := MeshInstance3D.new()
	var drill_m := CylinderMesh.new()
	drill_m.top_radius = 0.6
	drill_m.bottom_radius = 3.2
	drill_m.height = 2.8
	drill.mesh = drill_m
	drill.material_override = rust_mat
	drill.rotation_degrees.x = -90
	drill.position = Vector3(0.0, 2.8, -4.5)
	machine_root.add_child(drill)
	
	# Drill Teeth (Grinding bits)
	for i in range(12):
		var tooth := MeshInstance3D.new()
		var tooth_m := BoxMesh.new()
		tooth_m.size = Vector3(0.5, 0.5, 0.5)
		tooth.mesh = tooth_m
		tooth.material_override = rust_mat
		var angle := deg_to_rad(i * 30)
		tooth.position = Vector3(cos(angle) * 2.6, 2.8 + sin(angle) * 2.6, -4.8)
		machine_root.add_child(tooth)

	# Corrupted Red Surveillance Lights
	for i in range(6):
		var light_node := MeshInstance3D.new()
		var s_m := SphereMesh.new()
		s_m.radius = 0.2
		s_m.height = 0.4
		light_node.mesh = s_m
		var l_mat := StandardMaterial3D.new()
		l_mat.albedo_color = Color(1.0, 0.0, 0.0, 1.0)
		l_mat.emission_enabled = true
		l_mat.emission = Color(1.0, 0.0, 0.0, 1.0)
		l_mat.emission_energy_multiplier = 4.0
		light_node.material_override = l_mat
		light_node.position = Vector3(2.2 if i < 3 else -2.2, 5.0 - (i%3)*1.5, -2.0)
		machine_root.add_child(light_node)
		
		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.0, 0.0, 1.0)
		omni.light_energy = 2.5
		omni.omni_range = 6.0
		light_node.add_child(omni)

	# Toxic Runoff (Green glow puddle)
	var runoff := MeshInstance3D.new()
	runoff.name = "Runoff"
	var r_m := BoxMesh.new()
	r_m.size = Vector3(12.0, 0.08, 12.0)
	runoff.mesh = r_m
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.2, 0.9, 0.2, 0.7)
	r_mat.emission_enabled = true
	r_mat.emission = Color(0.1, 0.5, 0.1, 1.0)
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	runoff.material_override = r_mat
	runoff.position = Vector3(0.0, 0.22, -2.0)
	machine_root.add_child(runoff)

	# Rocks (half-submerged)
	for i in range(8):
		var rock := MeshInstance3D.new()
		var rock_m := BoxMesh.new()
		rock_m.size = Vector3(2.0, 2.0, 2.0)
		rock.mesh = rock_m
		var rock_mat := StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.2, 0.22, 0.24, 1.0)
		rock.material_override = rock_mat
		rock.position = Vector3(randf_range(-6, 6), 0.8, randf_range(-10, -4))
		rock.rotation = Vector3(randf()*2, randf()*2, randf()*2)
		machine_root.add_child(rock)
