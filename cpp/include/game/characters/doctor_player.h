#pragma once

#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class DoctorPlayer : public godot::CharacterBody3D {
	GDCLASS(DoctorPlayer, godot::CharacterBody3D);

	double move_speed = 5.0;
	bool can_move = true;

protected:
	static void _bind_methods();

public:
	DoctorPlayer() = default;
	~DoctorPlayer() = default;

	void _ready() override;
	void _physics_process(double delta) override;

	void move_player(double delta);
	void interact();
	void heal_target();
	void set_can_move(bool enabled);
	bool is_can_move() const;
};

} // namespace game
