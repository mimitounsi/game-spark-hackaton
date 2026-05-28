#pragma once

#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class CppPlayerController : public godot::CharacterBody3D {
	GDCLASS(CppPlayerController, godot::CharacterBody3D);

	double move_speed = 5.0;
	double jump_velocity = 6.0;
	double gravity = 18.0;

protected:
	static void _bind_methods();

public:
	CppPlayerController() = default;
	~CppPlayerController() = default;

	void _physics_process(double delta) override;

	void set_move_speed(double p_value);
	double get_move_speed() const;
	void set_jump_velocity(double p_value);
	double get_jump_velocity() const;
};

} // namespace game
