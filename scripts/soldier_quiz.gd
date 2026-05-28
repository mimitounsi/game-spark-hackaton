extends Control

const ENGINEER_SCENE := "res://scenes/engineer_scene.tscn"

var questions := [
	{
		"question": "What was the primary mission of the soldier?",
		"answers": [
			{"text": "Eliminate all enemies", "correct": false},
			{"text": "Protect the convoy and deliver it safely", "correct": true},
			{"text": "Explore the war zone", "correct": false}
		]
	},
	{
		"question": "When the convoy was under attack, what was the correct priority?",
		"answers": [
			{"text": "Save yourself first", "correct": false},
			{"text": "Protect the convoy even with risk", "correct": true},
			{"text": "Leave the convoy and fight enemies alone", "correct": false}
		]
	},
	{
		"question": "What happens if the convoy is not protected?",
		"answers": [
			{"text": "The mission becomes easier", "correct": false},
			{"text": "The engineer will have fewer or no resources", "correct": true},
			{"text": "Nothing changes", "correct": false}
		]
	},
	{
		"question": "Why is the convoy important for the next phase?",
		"answers": [
			{"text": "It contains weapons only", "correct": false},
			{"text": "It carries essential supplies to produce the cure", "correct": true},
			{"text": "It has no impact", "correct": false}
		]
	}
]

@onready var title_label: Label = $Center/Panel/VBox/Title
@onready var progress_label: Label = $Center/Panel/VBox/Progress
@onready var question_label: Label = $Center/Panel/VBox/QuestionPanel/QuestionInner/Question
@onready var answer_a: Button = $Center/Panel/VBox/Answers/AnswerA
@onready var answer_b: Button = $Center/Panel/VBox/Answers/AnswerB
@onready var answer_c: Button = $Center/Panel/VBox/Answers/AnswerC
@onready var feedback_label: Label = $Center/Panel/VBox/Feedback

var current_question := 0
var correct_answers := 0
var locked := false


func _ready() -> void:
	answer_a.pressed.connect(func(): _select_answer(0))
	answer_b.pressed.connect(func(): _select_answer(1))
	answer_c.pressed.connect(func(): _select_answer(2))
	_show_question()


func _show_question() -> void:
	locked = false
	feedback_label.text = ""
	var data: Dictionary = questions[current_question]
	title_label.text = "Convoy Transition Quiz"
	progress_label.text = "Question %d / %d" % [current_question + 1, questions.size()]
	question_label.text = data["question"]
	var answers: Array = data["answers"]
	answer_a.text = "A. %s" % answers[0]["text"]
	answer_b.text = "B. %s" % answers[1]["text"]
	answer_c.text = "C. %s" % answers[2]["text"]
	answer_a.disabled = false
	answer_b.disabled = false
	answer_c.disabled = false
	answer_a.visible = true
	answer_b.visible = true
	answer_c.visible = true


func _select_answer(index: int) -> void:
	if locked:
		return
	locked = true
	answer_a.disabled = true
	answer_b.disabled = true
	answer_c.disabled = true

	var answers: Array = questions[current_question]["answers"]
	var is_correct := bool(answers[index]["correct"])
	if is_correct:
		correct_answers += 1
		feedback_label.text = "Correct."
		feedback_label.modulate = Color(0.52, 1.0, 0.56, 1.0)
	else:
		feedback_label.text = "Wrong."
		feedback_label.modulate = Color(1.0, 0.52, 0.52, 1.0)

	await get_tree().create_timer(1.0).timeout
	current_question += 1
	if current_question >= questions.size():
		_finish_quiz()
	else:
		_show_question()


func _finish_quiz() -> void:
	GameState.soldier_quiz_score = correct_answers
	GameState.convoy_passed_quiz = correct_answers >= 3
	if not GameState.convoy_passed_quiz:
		GameState.convoy_resources = 0

	title_label.text = "Quiz Result"
	progress_label.text = "Score: %d / %d" % [correct_answers, questions.size()]
	answer_a.visible = false
	answer_b.visible = false
	answer_c.visible = false

	if GameState.convoy_passed_quiz:
		question_label.text = "WIN: the convoy passes to Scene 3."
		feedback_label.text = "3 or more correct answers. Transitioning..."
		feedback_label.modulate = Color(0.52, 1.0, 0.56, 1.0)
	else:
		question_label.text = "LOSE: the convoy is lost."
		feedback_label.text = "Less than 3 correct answers. Transitioning..."
		feedback_label.modulate = Color(1.0, 0.52, 0.52, 1.0)

	await get_tree().create_timer(2.2).timeout
	get_tree().change_scene_to_file(ENGINEER_SCENE)
