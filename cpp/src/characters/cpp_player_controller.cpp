#include "game/characters/cpp_player_controller.h"

#include <godot_cpp/classes/input.hpp>
#include <godot_cpp/classes/input_map.hpp>

using namespace godot;

namespace game {

void CppPlayerController::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_move_speed", "value"), &CppPlayerController::set_move_speed);
	ClassDB::bind_method(D_METHOD("get_move_speed"), &CppPlayerController::get_move_speed);
	ClassDB::bind_method(D_METHOD("set_jump_velocity", "value"), &CppPlayerController::set_jump_velocity);
	ClassDB::bind_method(D_METHOD("get_jump_velocity"), &CppPlayerController::get_jump_velocity);

	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "move_speed"), "set_move_speed", "get_move_speed");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "jump_velocity"), "set_jump_velocity", "get_jump_velocity");
}

void CppPlayerController::_physics_process(double delta) {
	Input *input = Input::get_singleton();
	Vector3 velocity = get_velocity();

	if (!is_on_floor()) {
		velocity.y -= gravity * delta;
	} else if (InputMap::get_singleton()->has_action("jump") && input->is_action_just_pressed("jump")) {
		velocity.y = jump_velocity;
	}

	double move_x = input->get_axis("move_left", "move_right");
	double move_z = input->get_axis("move_forward", "move_back");
	Vector3 direction(move_x, 0.0, move_z);
	if (direction.length() > 1.0) {
		direction = direction.normalized();
	}

	velocity.x = direction.x * move_speed;
	velocity.z = direction.z * move_speed;

	set_velocity(velocity);
	move_and_slide();
}

void CppPlayerController::set_move_speed(double p_value) {
	move_speed = p_value;
}

double CppPlayerController::get_move_speed() const {
	return move_speed;
}

void CppPlayerController::set_jump_velocity(double p_value) {
	jump_velocity = p_value;
}

double CppPlayerController::get_jump_velocity() const {
	return jump_velocity;
}

} // namespace game
