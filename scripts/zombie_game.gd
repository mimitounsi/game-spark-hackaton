extends Node3D

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ZOMBIE_SCENE := preload("res://scenes/zombie_enemy.tscn")

const CITY_BASE := preload("res://assets/city/gltf/base.gltf")
const CITY_ROAD := preload("res://assets/city/gltf/road_straight.gltf")
const CITY_CORNER := preload("res://assets/city/gltf/road_corner.gltf")
const CITY_JUNCTION := preload("res://assets/city/gltf/road_junction.gltf")
const CITY_CROSSING := preload("res://assets/city/gltf/road_straight_crossing.gltf")
const CITY_BUILDING_A := preload("res://assets/city/gltf/building_A.gltf")
const CITY_BUILDING_B := preload("res://assets/city/gltf/building_B.gltf")
const CITY_BUILDING_C := preload("res://assets/city/gltf/building_C.gltf")
const CITY_BUILDING_D := preload("res://assets/city/gltf/building_D.gltf")
const CITY_BUILDING_E := preload("res://assets/city/gltf/building_E.gltf")
const CITY_BUILDING_F := preload("res://assets/city/gltf/building_F.gltf")
const CITY_TAXI := preload("res://assets/city/gltf/car_taxi.gltf")
const CITY_POLICE := preload("res://assets/city/gltf/car_police.gltf")
const CITY_STREETLIGHT := preload("res://assets/city/gltf/streetlight.gltf")
const CITY_BENCH := preload("res://assets/city/gltf/bench.gltf")
const CITY_BUSH := preload("res://assets/city/gltf/bush.gltf")
const FOREST_TILE := preload("res://assets/forest/gltf/tiles/base/hex_grass.gltf")
const FOREST_TREE_A := preload("res://assets/forest/gltf/decoration/nature/trees_A_large.gltf")
const FOREST_TREE_B := preload("res://assets/forest/gltf/decoration/nature/trees_B_medium.gltf")
const LAB_TERRAIN := preload("res://assets/lab/gltf/terrain_low.gltf")
const LAB_BASE := preload("res://assets/lab/gltf/basemodule_A.gltf")
const LAB_TOWER := preload("res://assets/lab/gltf/structure_tall.gltf")
const LAB_TRUCK := preload("res://assets/lab/gltf/spacetruck_large.gltf")

@onready var world: Node3D = $World
@onready var city_decor: Node3D = $World/CityDecor
@onready var forest_decor: Node3D = $World/ForestDecor
@onready var lab_decor: Node3D = $World/LabDecor
@onready var zombies_root: Node3D = $Zombies
@onready var player_spawn: Marker3D = $PlayerSpawn
@onready var extraction_area: Area3D = $ExtractionZone
@onready var start_door_area: Area3D = $StartDoorZone
@onready var objective_label: Label = $CanvasLayer/HUD/Panel/VBoxContainer/Objective
@onready var status_label: Label = $CanvasLayer/HUD/Panel/VBoxContainer/Status
@onready var weapon_label: Label = $CanvasLayer/HUD/Panel/VBoxContainer/Weapon
@onready var help_label: Label = $CanvasLayer/HUD/Panel/VBoxContainer/Help
@onready var overlay: ColorRect = $CanvasLayer/Overlay
@onready var overlay_title: Label = $CanvasLayer/Overlay/Center/Panel/VBoxContainer/Title
@onready var overlay_subtitle: Label = $CanvasLayer/Overlay/Center/Panel/VBoxContainer/Subtitle
@onready var minimap_camera: Camera3D = $CanvasLayer/MinimapPanel/SubViewportContainer/SubViewport/MinimapCamera
@onready var zombie_radar: Control = $CanvasLayer/ZombieRadar
@onready var guide_beacon: Node3D = $GuideBeacon
@onready var chrono_label: Label = $CanvasLayer/ChronoLabel
@onready var points_label: Label = $CanvasLayer/PointsLabel
@onready var help_btn: Button = $CanvasLayer/HelpButton

var player: CharacterBody3D
var remaining_zombies := 0
var mission_complete := false
var mission_failed := false
var left_safe_room := true
var score := 0
var chrono_time := 0.0
var sick_helped := 0
var sick_people: Array[Node3D] = []
var _near_sick: Node3D = null
var _help_consumed := false
const TOTAL_SICK := 3
const HELP_DIST := 3.2


func _ready() -> void:
	_build_world()
	_spawn_player()
	_spawn_zombies()
	_spawn_sick_people()
	extraction_area.body_entered.connect(_on_extraction_body_entered)
	start_door_area.body_entered.connect(_on_start_door_body_entered)
	# Share the main scene's World3D with the minimap SubViewport so 3D objects are visible
	var subvp := minimap_camera.get_viewport() as SubViewport
	if subvp != null:
		subvp.world_3d = get_viewport().world_3d
	_update_hud()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart_level"):
		get_tree().reload_current_scene()

	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return

	# Chrono
	if not mission_failed:
		chrono_time += delta
		var mins := int(chrono_time) / 60
		var secs := int(chrono_time) % 60
		chrono_label.text = "⏱ %d:%02d" % [mins, secs]

	# Points display
	points_label.text = "⭐ %d pts" % score

	if minimap_camera != null and minimap_camera.is_inside_tree() and player.is_inside_tree():
		minimap_camera.global_position = player.global_position + Vector3(0.0, 45.0, 0.0)
		minimap_camera.rotation = Vector3(deg_to_rad(-90.0), 0.0, 0.0)

	if mission_complete:
		objective_label.text = "Mission complete: la voie vers le laboratoire est securisee."
	elif remaining_zombies > 0:
		objective_label.text = "Leila, medecin de terrain: nettoie la ville et la foret. Zombies restants: %d." % remaining_zombies
	elif sick_helped < TOTAL_SICK:
		objective_label.text = "Soigne les malades (%d / %d). Approche-toi et appuie sur le bouton." % [sick_helped, TOTAL_SICK]
	else:
		objective_label.text = "Tous les malades soignés ! Entre dans le portail violet."

	# Proximity check for sick people
	_near_sick = null
	for sp in sick_people:
		if not is_instance_valid(sp):
			continue
		if sp.is_inside_tree() and player.is_inside_tree() and player.global_position.distance_to(sp.global_position) <= HELP_DIST:
			_near_sick = sp
			break
	help_btn.visible = (_near_sick != null)

	# E key shortcut — single trigger only
	if Input.is_action_just_pressed("interact") and _near_sick != null and not _help_consumed:
		_help_consumed = true
		_on_help_btn_pressed()
	if not Input.is_action_pressed("interact"):
		_help_consumed = false

	_update_guide_beacon()


# ── Zombie radar draw ─────────────────────────────────────────────────────────
func _draw_zombie_radar() -> void:
	if player == null or not is_instance_valid(player):
		return

	var vp_size := zombie_radar.get_viewport_rect().size
	var center  := vp_size * 0.5
	# Radius of the screen circle inside which we show edge arrows
	var edge_r  := minf(vp_size.x, vp_size.y) * 0.42

	const CLOSE_DIST := 6.0     # world-units — show dot instead of arrow when this close
	const COLOR_FAR  := Color(1.0, 0.28, 0.12, 0.82)
	const COLOR_NEAR := Color(1.0, 0.72, 0.10, 0.95)
	const ARROW_SIZE := 11.0
	const DOT_R      := 6.0

	var player_pos := player.global_position
	var player_yaw := player.rotation.y   # radians, Y-up

	for node in get_tree().get_nodes_in_group("zombie"):
		if not is_instance_valid(node):
			continue
		var zombie := node as Node3D
		if zombie == null:
			continue
		# Vector from player to zombie in world XZ
		var diff := zombie.global_position - player_pos
		var dist  := Vector2(diff.x, diff.z).length()
		if dist < 0.1:
			continue

		# Rotate diff into screen space (forward = up on screen)
		var angle_world := atan2(diff.x, diff.z)
		var angle_screen := angle_world - player_yaw   # relative to player facing
		var dir_screen := Vector2(sin(angle_screen), -cos(angle_screen)).normalized()

		var col := COLOR_NEAR if dist < CLOSE_DIST else COLOR_FAR

		# Project onto screen
		var screen_pos := center + dir_screen * minf(dist * 4.0, edge_r)

		if dist < CLOSE_DIST:
			# Draw a filled dot when zombie is close
			zombie_radar.draw_circle(screen_pos, DOT_R, col)
		else:
			# Draw an arrow pointing toward the zombie at the edge of the indicator circle
			var edge_pos := center + dir_screen * edge_r
			# Arrow triangle: tip + two base corners
			var perp := Vector2(-dir_screen.y, dir_screen.x)
			var tip   := edge_pos + dir_screen * ARROW_SIZE
			var bl    := edge_pos - dir_screen * (ARROW_SIZE * 0.4) + perp * (ARROW_SIZE * 0.55)
			var br    := edge_pos - dir_screen * (ARROW_SIZE * 0.4) - perp * (ARROW_SIZE * 0.55)
			var pts   := PackedVector2Array([tip, bl, br])
			zombie_radar.draw_colored_polygon(pts, col)

			# Small distance label (metres)
			var dist_str := "%dm" % int(dist)
			zombie_radar.draw_string(
				ThemeDB.fallback_font,
				edge_pos + dir_screen * (ARROW_SIZE * 2.2) - Vector2(12, 6),
				dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
				col
			)


func _build_world() -> void:
	_build_city()
	_build_forest()
	_build_lab()


func _build_safe_room() -> void:
	pass


func _build_city() -> void:
	var city_scale := Vector3(8.0, 8.0, 8.0)
	# Road/base tiles have native y=[0.0, 0.1] → at city_scale their surface is at y=0.8.
	# Fix: scale y=1 so surface stays at 0.1, then offset -0.1 to put surface exactly at y=0.
	var road_scale := Vector3(8.0, 1.0, 8.0)
	const RY := -0.1  # road tile y offset so top surface lands at y=0
	var road_material := StandardMaterial3D.new()
	road_material.albedo_color = Color(0.25, 0.27, 0.31, 1.0)
	road_material.roughness = 0.96

	var lane_material := StandardMaterial3D.new()
	lane_material.albedo_color = Color(0.95, 0.86, 0.45, 1.0)
	lane_material.roughness = 0.8

	var block_positions := [
		Vector3.ZERO,
		Vector3(0.0, 0.0, -12.0),
		Vector3(0.0, 0.0, 12.0),
		Vector3(-12.0, 0.0, 0.0),
		Vector3(12.0, 0.0, 0.0)
	]
	for bp in block_positions:
		_place_scene(CITY_BASE, city_decor, Vector3(bp.x, RY, bp.z), road_scale)

	# Clean road surfaces to make the streets feel more continuous and readable.
	_create_visual_box(Vector3(0.0, 0.03, 0.0), Vector3(14.0, 0.04, 64.0), road_material)
	_create_visual_box(Vector3(0.0, 0.03, 0.0), Vector3(64.0, 0.04, 14.0), road_material)
	_create_visual_box(Vector3(0.0, 0.035, 0.0), Vector3(0.25, 0.02, 64.0), lane_material)
	_create_visual_box(Vector3(0.0, 0.035, 0.0), Vector3(64.0, 0.02, 0.25), lane_material)
	_create_visual_box(Vector3(-3.2, 0.035, 0.0), Vector3(0.18, 0.02, 64.0), lane_material)
	_create_visual_box(Vector3(3.2, 0.035, 0.0), Vector3(0.18, 0.02, 64.0), lane_material)
	_create_visual_box(Vector3(0.0, 0.035, -3.2), Vector3(64.0, 0.02, 0.18), lane_material)
	_create_visual_box(Vector3(0.0, 0.035, 3.2), Vector3(64.0, 0.02, 0.18), lane_material)

	_place_scene(CITY_CROSSING, city_decor, Vector3(0.0, RY, 0.0), road_scale)
	for z in [-18.0, -6.0, 6.0, 18.0]:
		_place_scene(CITY_ROAD, city_decor, Vector3(0.0, RY, z), road_scale)
	for x in [-18.0, -6.0, 6.0, 18.0]:
		_place_scene(CITY_ROAD, city_decor, Vector3(x, RY, 0.0), road_scale, 90.0)

	_place_scene(CITY_CORNER, city_decor, Vector3(-24.0, RY, -24.0), road_scale, 270.0)
	_place_scene(CITY_CORNER, city_decor, Vector3(24.0,  RY, -24.0), road_scale, 0.0)
	_place_scene(CITY_CORNER, city_decor, Vector3(-24.0, RY,  24.0), road_scale, 180.0)
	_place_scene(CITY_CORNER, city_decor, Vector3(24.0,  RY,  24.0), road_scale, 90.0)

	_place_scene(CITY_JUNCTION, city_decor, Vector3(-12.0, RY, -24.0), road_scale, 270.0)
	_place_scene(CITY_JUNCTION, city_decor, Vector3(12.0,  RY, -24.0), road_scale, 270.0)
	_place_scene(CITY_JUNCTION, city_decor, Vector3(-12.0, RY,  24.0), road_scale, 90.0)
	_place_scene(CITY_JUNCTION, city_decor, Vector3(12.0,  RY,  24.0), road_scale, 90.0)

	_place_scene(CITY_BUILDING_A, city_decor, Vector3(-18.0, -0.05, -18.0), city_scale)
	_place_scene(CITY_BUILDING_B, city_decor, Vector3(18.0, -0.05, -18.0), city_scale)
	_place_scene(CITY_BUILDING_C, city_decor, Vector3(-18.0, -0.05, 18.0), city_scale, 90.0)
	_place_scene(CITY_BUILDING_D, city_decor, Vector3(18.0, -0.05, 18.0), city_scale, 180.0)
	_place_scene(CITY_BUILDING_E, city_decor, Vector3(-30.0, -0.05, -6.0), city_scale, 180.0)
	_place_scene(CITY_BUILDING_F, city_decor, Vector3(30.0, -0.05, 6.0), city_scale)
	# Cars: wheel bottom is at native y≈-0.061 → at scale 8, position y=0.49 puts wheels at y=0
	_place_scene(CITY_TAXI, city_decor, Vector3(8.0, 0.49, 3.0), city_scale)
	_place_scene(CITY_POLICE, city_decor, Vector3(-8.0, 0.49, -3.0), city_scale, 180.0)
	_place_scene(CITY_STREETLIGHT, city_decor, Vector3(-4.5, -0.12, -4.5), city_scale)
	_place_scene(CITY_STREETLIGHT, city_decor, Vector3(4.5, -0.12, -4.5), city_scale)
	_place_scene(CITY_STREETLIGHT, city_decor, Vector3(-4.5, -0.12, 4.5), city_scale, 180.0)
	_place_scene(CITY_STREETLIGHT, city_decor, Vector3(4.5, -0.12, 4.5), city_scale, 180.0)
	_place_scene(CITY_BENCH, city_decor, Vector3(-14.0, -0.04, -4.0), city_scale)
	_place_scene(CITY_BENCH, city_decor, Vector3(14.0, -0.04, 4.0), city_scale, 180.0)
	_place_scene(CITY_BUSH, city_decor, Vector3(-16.0, -0.03, 6.0), city_scale)
	_place_scene(CITY_BUSH, city_decor, Vector3(16.0, -0.03, -6.0), city_scale)

	# Building collision — precise 16×16m footprints, heights from GLTF bounding boxes.
	# Each building is centered at its placement position; half-height = (scale8_height / 2).
	# A/B: height 13.2 → half=6.6.  C/D: height ~23.8 → half=11.9.  E/F: height 18.8 → half=9.4.
	_create_blocker(Vector3(-18.0, 6.6,  -18.0), Vector3(16.0, 13.2, 16.0))   # A
	_create_blocker(Vector3(18.0,  6.6,  -18.0), Vector3(16.0, 13.2, 16.0))   # B
	_create_blocker(Vector3(-18.0, 11.9,  18.0), Vector3(16.0, 23.8, 16.0))   # C
	_create_blocker(Vector3(18.0,  11.9,  18.0), Vector3(16.0, 23.8, 16.0))   # D
	_create_blocker(Vector3(-30.0,  9.4,  -6.0), Vector3(16.0, 18.8, 16.0))   # E
	_create_blocker(Vector3(30.0,   9.4,   6.0), Vector3(16.0, 18.8, 16.0))   # F
	# Car blockers: center at y=0.9 (height 1.8) so they cover y=0 to y=1.8
	_create_blocker(Vector3(8.0, 0.9, 3.0), Vector3(3.2, 1.8, 6.0))
	_create_blocker(Vector3(-8.0, 0.9, -3.0), Vector3(3.2, 1.8, 6.0))
	_create_blocker(Vector3(-14.0, 0.55, -4.0), Vector3(3.4, 1.1, 1.4))
	_create_blocker(Vector3(14.0, 0.55, 4.0), Vector3(3.4, 1.1, 1.4))
	_create_blocker(Vector3(-16.0, 0.8, 6.0), Vector3(2.2, 1.6, 2.2))
	_create_blocker(Vector3(16.0, 0.8, -6.0), Vector3(2.2, 1.6, 2.2))
	_create_blocker(Vector3(-4.5, 1.6, -4.5), Vector3(0.8, 3.2, 0.8))
	_create_blocker(Vector3(4.5, 1.6, -4.5), Vector3(0.8, 3.2, 0.8))
	_create_blocker(Vector3(-4.5, 1.6, 4.5), Vector3(0.8, 3.2, 0.8))
	_create_blocker(Vector3(4.5, 1.6, 4.5), Vector3(0.8, 3.2, 0.8))

	# Road edge blockers keep the player inside the intended play space.
	_create_blocker(Vector3(-40.0, 2.0, 0.0), Vector3(2.0, 4.0, 92.0))
	_create_blocker(Vector3(40.0, 2.0, 0.0), Vector3(2.0, 4.0, 92.0))
	_create_blocker(Vector3(0.0, 2.0, -40.0), Vector3(92.0, 4.0, 2.0))
	_create_blocker(Vector3(-34.5, 2.0, 26.0), Vector3(11.0, 4.0, 2.0))
	_create_blocker(Vector3(34.5, 2.0, 26.0), Vector3(11.0, 4.0, 2.0))
	_create_blocker(Vector3(-26.0, 2.0, 34.5), Vector3(2.0, 4.0, 11.0))
	_create_blocker(Vector3(26.0, 2.0, 34.5), Vector3(2.0, 4.0, 11.0))

func _build_forest() -> void:
	var forest_scale := Vector3(8.0, 8.0, 8.0)
	var forest_offset := Vector3(0.0, 0.0, 96.0)
	var tile_positions := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(5.2, 0.0, -3.0),
		Vector3(-5.2, 0.0, -3.0),
		Vector3(0.0, 0.0, 6.0),
		Vector3(10.4, 0.0, 0.0),
		Vector3(-10.4, 0.0, 0.0)
	]
	for tile_position in tile_positions:
		_place_scene(FOREST_TILE, forest_decor, forest_offset + tile_position, forest_scale)

	_place_scene(FOREST_TREE_A, forest_decor, forest_offset + Vector3(-6.0, 0.0, 4.0), forest_scale)
	_place_scene(FOREST_TREE_A, forest_decor, forest_offset + Vector3(8.0, 0.0, 10.0), forest_scale)
	_place_scene(FOREST_TREE_B, forest_decor, forest_offset + Vector3(-12.0, 0.0, 11.0), forest_scale)
	_place_scene(FOREST_TREE_B, forest_decor, forest_offset + Vector3(12.0, 0.0, -2.0), forest_scale)

	_create_blocker(forest_offset + Vector3(-6.0, 1.4, 4.0), Vector3(3.0, 2.8, 3.0))
	_create_blocker(forest_offset + Vector3(8.0, 1.4, 10.0), Vector3(3.0, 2.8, 3.0))
	_create_blocker(forest_offset + Vector3(-12.0, 1.4, 11.0), Vector3(3.4, 2.8, 3.4))
	_create_blocker(forest_offset + Vector3(12.0, 1.4, -2.0), Vector3(3.4, 2.8, 3.4))
	_create_blocker(Vector3(0.0, 2.0, 138.0), Vector3(70.0, 4.0, 2.0))


func _build_lab() -> void:
	var lab_scale := Vector3(8.0, 8.0, 8.0)
	var lab_origin := Vector3(0.0, 0.0, 150.0)
	_place_scene(LAB_TERRAIN, lab_decor, lab_origin, lab_scale)
	_place_scene(LAB_BASE, lab_decor, lab_origin + Vector3(0.0, 0.0, -2.0), lab_scale)
	_place_scene(LAB_TOWER, lab_decor, lab_origin + Vector3(8.0, 0.0, -1.0), lab_scale)
	_place_scene(LAB_TRUCK, lab_decor, lab_origin + Vector3(-7.0, 0.0, 5.0), lab_scale, 25.0)

	_create_blocker(lab_origin + Vector3(0.0, 2.4, -2.0), Vector3(9.0, 4.8, 9.0))
	_create_blocker(lab_origin + Vector3(8.0, 3.6, -1.0), Vector3(6.0, 7.2, 6.0))


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody3D
	add_child(player)
	player.global_position = player_spawn.global_position
	player.rotation_degrees.y = 180.0
	player.health_changed.connect(_on_player_health_changed)
	player.player_died.connect(_on_player_died)
	player.weapon_changed.connect(_on_weapon_changed)


func _update_guide_beacon() -> void:
	if guide_beacon == null:
		return

	if mission_complete:
		guide_beacon.visible = false
		return

	guide_beacon.visible = true
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.004) * 0.08
	guide_beacon.scale = Vector3.ONE * pulse

	if remaining_zombies > 0:
		guide_beacon.global_position = Vector3(0.0, 0.0, 0.0)
	else:
		if extraction_area != null and extraction_area.is_inside_tree():
			guide_beacon.global_position = extraction_area.global_position


func _spawn_zombies() -> void:
	var spawn_positions := [
		Vector3( 3.0, 0.0,  3.0),
		Vector3(-3.0, 0.0,  4.0),
		Vector3( 5.0, 0.0, -3.0),
		Vector3(-5.0, 0.0, -2.0),
		Vector3( 0.0, 0.0,  6.0),
		Vector3( 7.0, 0.0,  1.0),
		Vector3(-7.0, 0.0,  0.0)
	]

	# GameState.convoy_resources: 0-10 → fewer resources = more zombies (enemy_pressure)
	# 10 res → 7 zombies (base). 0 res → 14 zombies (double pressure).
	var res: int = clampi(GameState.convoy_resources as int, 0, 10)
	var extra: int = int((10 - res) * 0.7)   # 0 to 7 extra spawns
	var extra_positions := [
		Vector3( 2.0, 0.0, -6.0), Vector3(-4.0, 0.0,  7.0),
		Vector3( 8.0, 0.0, -5.0), Vector3(-6.0, 0.0, -7.0),
		Vector3( 1.0, 0.0,  9.0), Vector3(-2.0, 0.0, -9.0),
		Vector3( 9.0, 0.0,  6.0)
	]

	for spawn_position in spawn_positions:
		var zombie := ZOMBIE_SCENE.instantiate()
		zombies_root.add_child(zombie)
		zombie.global_position = spawn_position
		zombie.died.connect(_on_zombie_died)
		remaining_zombies += 1

	for i in range(mini(extra, extra_positions.size())):
		var zombie := ZOMBIE_SCENE.instantiate()
		zombies_root.add_child(zombie)
		zombie.global_position = extra_positions[i]
		zombie.died.connect(_on_zombie_died)
		remaining_zombies += 1

	# Set enemy pressure level for Part 3
	if res >= 7:
		GameState.enemy_pressure = 1
	elif res >= 4:
		GameState.enemy_pressure = 2
	else:
		GameState.enemy_pressure = 3


func _place_scene(scene: PackedScene, parent: Node3D, target_position: Vector3, target_scale: Vector3, rotation_y_degrees := 0.0) -> void:
	var instance := scene.instantiate() as Node3D
	parent.add_child(instance)
	instance.position = target_position
	instance.scale = target_scale
	instance.rotation_degrees.y = rotation_y_degrees


func _on_zombie_died() -> void:
	remaining_zombies = max(remaining_zombies - 1, 0)
	_update_hud()


func _spawn_sick_people() -> void:
	var positions := [
		Vector3(-12.0, 0.0,  8.0),
		Vector3( 12.0, 0.0, -8.0),
		Vector3(  0.0, 0.0, 14.0),
	]
	for pos in positions:
		var sick := _make_sick_person(pos)
		add_child(sick)
		sick_people.append(sick)


func _make_sick_person(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos

	# Body
	var mesh_inst := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.4
	mesh_inst.mesh = capsule
	mesh_inst.position = Vector3(0, 0.7, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.6, 0.2, 1)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.2, 0.0, 1)
	mesh_inst.material_override = mat
	root.add_child(mesh_inst)

	# Glow
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.2, 0)
	light.light_color = Color(1.0, 0.6, 0.1, 1)
	light.omni_range = 4.0
	light.light_energy = 1.4
	root.add_child(light)

	# Floating label
	var lbl := Label3D.new()
	lbl.text = "🤒 Malade"
	lbl.font_size = 36
	lbl.position = Vector3(0, 2.2, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.7, 0.2, 1)
	root.add_child(lbl)

	return root


func _on_help_btn_pressed() -> void:
	if _near_sick == null or not is_instance_valid(_near_sick):
		return
	var sp := _near_sick
	_near_sick = null
	sick_people.erase(sp)
	sp.queue_free()
	sick_helped += 1
	score += 10
	GameState.doctor_supplies_collected = sick_helped  # carry supplies into final level
	help_btn.visible = false
	help_btn.release_focus()
	_update_hud()


func _on_player_health_changed(current: int, maximum: int) -> void:
	status_label.text = "Vie: %d / %d | Zombies: %d" % [current, maximum, remaining_zombies]


func _on_weapon_changed(weapon_name: String, damage: int, range_value: float) -> void:
	weapon_label.text = "Arme: %s | Degats: %d | Portee: %.1f" % [weapon_name, damage, range_value]


func _on_player_died() -> void:
	mission_failed = true
	# Write failure state to GameState
	GameState.convoy_resources = 0
	GameState.enemy_pressure = 3
	overlay.visible = true
	overlay_title.text = "Defaite"
	overlay_subtitle.text = "Les zombies ont submerge la zone. Appuie sur R pour recommencer."
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_extraction_body_entered(body: Node3D) -> void:
	if body != player:
		return
	if remaining_zombies > 0 or mission_failed:
		return

	mission_complete = true
	# Write soldier results to GameState before transitioning to Part 3
	var hp_ratio := 1.0
	if player != null and is_instance_valid(player):
		hp_ratio = float(player.get_health()) / float(player.max_health)
	GameState.convoy_resources = clampi(int((GameState.convoy_resources as int) * hp_ratio), 0, 10)
	overlay.visible = true
	overlay_title.text = "Objectif Accompli !"
	overlay_subtitle.text = "La ville est securisee. Transition vers la Partie 3…"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(3.0).timeout
	get_tree().call_deferred("change_scene_to_file", "res://scenes/soldier_part2.tscn")


func _on_portal_body_entered(body: Node3D) -> void:
	if body != player:
		return
	if remaining_zombies > 0:
		return
	if sick_helped < TOTAL_SICK:
		return
	get_tree().call_deferred("change_scene_to_file", "res://scenes/soldier_part2.tscn")


func _on_start_door_body_entered(body: Node3D) -> void:
	if body != player or left_safe_room:
		return

	left_safe_room = true
	overlay.visible = true
	overlay_title.text = "Mission Start"
	overlay_subtitle.text = "Tu incarnes Leila, medecin armee. Elimine les zombies puis atteins le laboratoire."
	await get_tree().create_timer(1.5).timeout
	if not mission_failed and not mission_complete:
		overlay.visible = false


func _update_hud() -> void:
	if player != null and is_instance_valid(player):
		status_label.text = "Vie: %d / %d | Zombies: %d | Malades: %d / %d" % [player.get_health(), player.max_health, remaining_zombies, sick_helped, TOTAL_SICK]
		weapon_label.text = "Arme: %s" % player.get_weapon_name()
	else:
		status_label.text = "Vie: -- | Zombies: %d | Malades: %d / %d" % [remaining_zombies, sick_helped, TOTAL_SICK]
		weapon_label.text = "Arme: --"

	help_label.text = "Fleches/stick bouger | Shift/L3 courir | Souris/stick D viser | X/RB tirer | E=Aider malade"


func _create_box(target_position: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = target_position

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)


func _create_visual_box(target_position: Vector3, size: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	add_child(mesh_instance)
	mesh_instance.position = target_position

	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material


func _create_blocker(target_position: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = target_position

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)


func _create_floor_plate(target_position: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = target_position

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)
