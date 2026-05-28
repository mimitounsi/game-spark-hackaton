extends Area3D

signal collected(kind: String, amount: int, weapon_name: String)

@export var kind := "ammo"
@export var amount := 12
@export var weapon_name := ""

@onready var visual: MeshInstance3D = $Visual
@onready var glow: OmniLight3D = $Glow

var _base_y := 0.0
var _time := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_base_y = position.y
	_apply_theme()


func _process(delta: float) -> void:
	_time += delta
	rotation.y += delta * 1.1
	position.y = _base_y + sin(_time * 2.2) * 0.12


func _apply_theme() -> void:
	var mesh := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	match kind:
		"bridge_crate":
			mesh.size = Vector3(0.95, 0.95, 0.95)
			mat.albedo_color = Color(0.56, 0.36, 0.18, 1.0)
			mat.emission = Color(0.38, 0.22, 0.08, 1.0)
			mat.emission_energy_multiplier = 0.9
			glow.light_color = Color(0.86, 0.62, 0.34, 1.0)
		"weapon":
			mesh.size = Vector3(0.75, 1.1, 0.75)
			mat.albedo_color = Color(0.22, 0.56, 0.95, 0.95)
			mat.emission = Color(0.18, 0.6, 1.0, 1.0)
			mat.emission_energy_multiplier = 1.8
			glow.light_color = Color(0.22, 0.62, 1.0, 1.0)
		"health":
			mesh.size = Vector3(0.78, 0.78, 0.78)
			mat.albedo_color = Color(0.24, 0.92, 0.42, 0.95)
			mat.emission = Color(0.12, 0.8, 0.28, 1.0)
			mat.emission_energy_multiplier = 1.8
			glow.light_color = Color(0.2, 1.0, 0.35, 1.0)
		_:
			mesh.size = Vector3(0.8, 0.58, 0.8)
			mat.albedo_color = Color(1.0, 0.76, 0.24, 0.95)
			mat.emission = Color(1.0, 0.56, 0.08, 1.0)
			mat.emission_energy_multiplier = 1.9
			glow.light_color = Color(1.0, 0.72, 0.18, 1.0)

	visual.mesh = mesh
	visual.material_override = mat


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	match kind:
		"ammo":
			if body.has_method("pickup_ammo"):
				body.pickup_ammo(amount)
		"weapon":
			if body.has_method("pickup_weapon_supply"):
				body.pickup_weapon_supply(weapon_name, amount)
		"health":
			if body.has_method("heal"):
				body.heal(amount)
		"bridge_crate":
			pass

	emit_signal("collected", kind, amount, weapon_name)
	queue_free()
