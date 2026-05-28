extends Control

# ─── Références UI ────────────────────────────────────────────────────────────
@onready var panel_intro    : Control = $PanelIntro
@onready var panel_dilemma1 : Control = $PanelDilemma1
@onready var panel_dilemma2 : Control = $PanelDilemma2
@onready var panel_resources: Control = $PanelResources
@onready var panel_summary  : Control = $PanelSummary

@onready var lbl_summary    : RichTextLabel = $PanelSummary/VBox/LblSummary
@onready var slider_res     : HSlider       = $PanelResources/VBox/SliderRes
@onready var lbl_res_value  : Label         = $PanelResources/VBox/LblResValue

# ─── État interne ─────────────────────────────────────────────────────────────
var _choice_scientist := false
var _choice_civilians := false
var _choice_heal_enemy := false

# ─── Init ─────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_show_panel(panel_intro)
	slider_res.min_value = 0
	slider_res.max_value = 10
	slider_res.step      = 1
	slider_res.value     = 10
	_on_slider_res_changed(10.0)
	slider_res.value_changed.connect(_on_slider_res_changed)

# ─── Navigation entre panneaux ────────────────────────────────────────────────
func _show_panel(panel: Control) -> void:
	for p in [panel_intro, panel_dilemma1, panel_dilemma2, panel_resources, panel_summary]:
		p.visible = (p == panel)

# ─── Boutons Intro ────────────────────────────────────────────────────────────
func _on_btn_start_pressed() -> void:
	_show_panel(panel_dilemma1)

# ─── Dilemme 1 : Groupe vs Individu ──────────────────────────────────────────
func _on_btn_scientist_pressed() -> void:
	_choice_scientist = true
	_choice_civilians = false
	_show_panel(panel_dilemma2)

func _on_btn_civilians_pressed() -> void:
	_choice_scientist = false
	_choice_civilians = true
	_show_panel(panel_dilemma2)

# ─── Dilemme 2 : Soigner l'Ennemi ────────────────────────────────────────────
func _on_btn_heal_pressed() -> void:
	_choice_heal_enemy = true
	_show_panel(panel_resources)

func _on_btn_refuse_pressed() -> void:
	_choice_heal_enemy = false
	_show_panel(panel_resources)

# ─── Allocation des Ressources ────────────────────────────────────────────────
func _on_slider_res_changed(value: float) -> void:
	lbl_res_value.text = str(int(value)) + " / 10"

func _on_btn_confirm_resources_pressed() -> void:
	var res_amount := int(slider_res.value)
	# Construire le résumé
	var txt := "[b]Récapitulatif de vos choix :[/b]\n\n"
	if _choice_scientist:
		txt += "• Vous avez [color=cyan]sauvé le Scientifique[/color] — il pourra aider à réparer le laboratoire.\n"
	else:
		txt += "• Vous avez [color=yellow]sauvé 5 Civils[/color] — le moral de l'équipe est renforcé.\n"
	if _choice_heal_enemy:
		txt += "• Vous avez [color=orange]soigné l'Ennemi[/color] — peut-être une erreur…\n"
	else:
		txt += "• Vous avez [color=green]refusé de soigner l'Ennemi[/color] — décision pragmatique.\n"
	txt += "• Fournitures envoyées au convoi : [color=red]" + str(res_amount) + " / 10[/color]\n"
	txt += "\n[i]Le convoi part. Le soldat prend le relais…[/i]"
	lbl_summary.text = txt
	_show_panel(panel_summary)

# ─── Départ du Convoi → Partie 2 ─────────────────────────────────────────────
func _on_btn_send_convoy_pressed() -> void:
	# Écrire les choix dans le singleton GameState
	GameState.saved_scientist  = _choice_scientist
	GameState.saved_civilians  = _choice_civilians
	GameState.treated_enemy    = _choice_heal_enemy
	GameState.doctor_resources = int(slider_res.value)
	GameState.convoy_resources = int(slider_res.value)  # point de départ pour P2
	# Transition vers la ville (Niveau 1 — combat de zombies)
	get_tree().change_scene_to_file("res://scenes/zombie_city_game.tscn")
