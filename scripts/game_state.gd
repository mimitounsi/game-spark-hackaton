extends Node

# Part 1 - Doctor choices
var saved_scientist := false
var saved_civilians := false
var treated_enemy := false
var doctor_resources := 10

# Part 2 - Soldier results
var convoy_resources := 10
var enemy_pressure := 1
var convoy_passed_quiz := false
var soldier_quiz_score := 0

# Doctor Level 1 mission tracking
var doctor_supplies_collected := 0
var doctor_patients_saved     := 0
var doctor_level_completed    := false
var doctor_timer_remaining    := 180.0

# Part 3 - Engineer
var engineer_win := false

# Ending
var ending := ""


func reset() -> void:
	saved_scientist = false
	saved_civilians = false
	treated_enemy = false
	doctor_resources = 10
	convoy_resources = 10
	enemy_pressure = 1
	convoy_passed_quiz = false
	soldier_quiz_score = 0
	doctor_supplies_collected = 0
	doctor_patients_saved     = 0
	doctor_level_completed    = false
	doctor_timer_remaining    = 180.0
	engineer_win = false
	ending = ""
