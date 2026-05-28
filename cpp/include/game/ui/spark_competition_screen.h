#pragma once

#include <godot_cpp/classes/button.hpp>
#include <godot_cpp/classes/control.hpp>
#include <godot_cpp/classes/label.hpp>
#include <godot_cpp/classes/rich_text_label.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class SparkCompetitionScreen : public godot::Control {
	GDCLASS(SparkCompetitionScreen, godot::Control);

	godot::Label *title_label = nullptr;
	godot::Label *phase_label = nullptr;
	godot::RichTextLabel *prompt_label = nullptr;
	godot::RichTextLabel *feedback_label = nullptr;
	godot::RichTextLabel *stats_label = nullptr;
	godot::Button *choice_a_button = nullptr;
	godot::Button *choice_b_button = nullptr;

	int current_step = 0;
	bool finished = false;
	bool happy_ending = false;

	int food = 6;
	int medicine = 5;
	int morale = 5;
	int convoy = 5;
	int soldiers = 4;
	int engineer_time = 4;
	int enemy_pressure = 2;
	int cure_potential = 0;

	bool scientist_saved = false;
	bool civilians_supported = false;
	bool enemy_treated = false;
	bool intel_gained = false;
	bool bridge_secured = false;

	godot::String feedback_text;

	static void _bind_methods();

public:
	SparkCompetitionScreen() = default;
	~SparkCompetitionScreen() = default;

	void _ready() override;

	void reset_game_state();
	godot::String get_phase_name() const;
	godot::String get_title_text() const;
	godot::String get_prompt_text() const;
	godot::String get_choice_a_text() const;
	godot::String get_choice_b_text() const;
	godot::String get_stats_text() const;
	void compute_ending(int p_final_choice);
	void apply_choice(int p_choice);
	void refresh_ui();
	void _on_choice_a_pressed();
	void _on_choice_b_pressed();
};

} // namespace game
