extends Node3D

# ─── Constants ────────────────────────────────────────────────────────────────
const NEXT_SCENE       := "res://scenes/soldier_part2.tscn"
const TOTAL_SUPPLIES   := 4
const TOTAL_PATIENTS   := 4
const MISSION_TIME     := 180.0   # seconds

# ─── Node references (assigned in _ready) ─────────────────────────────────────
@onready var hud_label      : Label = $HUD/LblStatus
@onready var timer_label    : Label = $HUD/LblTimer
@onready var gate_body      : Node3D = $Gate
@onready var supplies_root  : Node3D = $Supplies
@onready var patients_root  : Node3D = $Patients
@onready var player_node    : Node3D = $Player
@onready var mission_timer  : Timer  = $MissionTimer

# ─── State ────────────────────────────────────────────────────────────────────
var _supplies_collected := 0
var _patients_saved     := 0
var _gate_open          := false
var _time_remaining     := MISSION_TIME

# ─── Init ─────────────────────────────────────────────────────────────────────
func _ready() -> void:
	GameState.doctor_supplies_collected = 0
	GameState.doctor_patients_saved     = 0
	GameState.doctor_level_completed    = false
	GameState.doctor_timer_remaining    = MISSION_TIME

	_setup_supplies()
	_setup_patients()
	_lock_gate()
	_update_hud()

	mission_timer.wait_time = MISSION_TIME
	mission_timer.one_shot  = true
	mission_timer.timeout.connect(_on_time_up)
	mission_timer.start()

# ─── Per-frame ────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	_time_remaining = max(0.0, mission_timer.time_left)
	GameState.doctor_timer_remaining = _time_remaining
	var mins := int(_time_remaining) / 60
	var secs := int(_time_remaining) % 60
	timer_label.text = "⏱ %d:%02d" % [mins, secs]

# ─── Supply setup ─────────────────────────────────────────────────────────────
func _setup_supplies() -> void:
	var positions := [
		Vector3(-8,  0,  4),
		Vector3( 8,  0,  4),
		Vector3(-6,  0, -6),
		Vector3( 6,  0, -6),
	]
	for i in TOTAL_SUPPLIES:
		var supply := _make_supply(i, positions[i])
		supplies_root.add_child(supply)

func _make_supply(id: int, pos: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = "Supply%d" % id
	area.position = pos

	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.8
	col.shape = shape
	area.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.4
	sphere.height = 0.8
	mesh_inst.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.8, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.6, 0.2)
	mesh_inst.material_override = mat
	area.add_child(mesh_inst)

	var light := OmniLight3D.new()
	light.light_color = Color(0.3, 1.0, 0.5)
	light.omni_range = 3.0
	light.light_energy = 1.2
	area.add_child(light)

	area.body_entered.connect(_on_supply_collected.bind(area))
	return area

# ─── Patient setup ────────────────────────────────────────────────────────────
func _setup_patients() -> void:
	var positions := [
		Vector3(-10, 0,  0),
		Vector3( 10, 0,  0),
		Vector3(  0, 0, 10),
		Vector3(  0, 0, -10),
	]
	for i in TOTAL_PATIENTS:
		var patient := _make_patient(i, positions[i])
		patients_root.add_child(patient)

func _make_patient(id: int, pos: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = "Patient%d" % id
	area.position = pos

	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.6
	shape.height = 1.6
	col.shape = shape
	col.position = Vector3(0, 0.8, 0)
	area.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	mesh_inst.position = Vector3(0, 0.8, 0)
	mesh_inst.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.3, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.1, 0.1)
	mesh_inst.material_override = mat
	area.add_child(mesh_inst)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.3, 0.3)
	light.omni_range = 3.5
	light.light_energy = 1.0
	area.add_child(light)

	area.body_entered.connect(_on_patient_cured.bind(area))
	return area

# ─── Gate ─────────────────────────────────────────────────────────────────────
func _lock_gate() -> void:
	_gate_open = false
	if gate_body:
		gate_body.visible = true

func _open_gate() -> void:
	if _gate_open:
		return
	_gate_open = true
	GameState.doctor_level_completed = true
	if gate_body:
		gate_body.visible = false
	_update_hud()

# ─── Collection callbacks ─────────────────────────────────────────────────────
func _on_supply_collected(body: Node, supply: Area3D) -> void:
	if not body.is_in_group("player"):
		return
	if not supply.is_inside_tree():
		return
	_supplies_collected += 1
	GameState.doctor_supplies_collected = _supplies_collected
	supply.queue_free()
	_update_hud()

func _on_patient_cured(body: Node, patient: Area3D) -> void:
	if not body.is_in_group("player"):
		return
	if _supplies_collected <= 0:
		return
	if not patient.is_inside_tree():
		return
	_supplies_collected -= 1
	GameState.doctor_supplies_collected = _supplies_collected
	_patients_saved += 1
	GameState.doctor_patients_saved = _patients_saved
	patient.queue_free()
	_update_hud()

	if _patients_saved >= TOTAL_PATIENTS:
		_open_gate()

# ─── Gate trigger: player walks through ───────────────────────────────────────
func _on_gate_area_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if _gate_open:
		_finish_level()

# ─── Win / Lose ───────────────────────────────────────────────────────────────
func _finish_level() -> void:
	GameState.doctor_level_completed = true
	get_tree().change_scene_to_file(NEXT_SCENE)

func _on_time_up() -> void:
	# Time ran out — still advance so the game doesn't hard-block
	GameState.doctor_level_completed = false
	get_tree().change_scene_to_file(NEXT_SCENE)

# ─── HUD ──────────────────────────────────────────────────────────────────────
func _update_hud() -> void:
	var s := _supplies_collected
	var p := _patients_saved
	var gate_txt := ""
	if _gate_open:
		gate_txt = "\n[color=lime]PORTAIL OUVERT — Avancez ![/color]"
	elif p >= TOTAL_PATIENTS:
		gate_txt = ""
	else:
		gate_txt = "\n[color=red]Portail verrouillé (%d/4 patients soignés)[/color]" % p
	hud_label.text = "💊 Fournitures : %d   |   🏥 Patients sauvés : %d / %d%s" % [s, p, TOTAL_PATIENTS, gate_txt]
