#include "game/characters/engineer_player.h"

using namespace godot;

namespace game {

void EngineerPlayer::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_can_move", "enabled"), &EngineerPlayer::set_can_move);
	ClassDB::bind_method(D_METHOD("is_can_move"), &EngineerPlayer::is_can_move);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "can_move"), "set_can_move", "is_can_move");
}

void EngineerPlayer::_ready() {}
void EngineerPlayer::_physics_process(double delta) { if (can_move) { move_player(delta); } }
void EngineerPlayer::move_player(double) {}
void EngineerPlayer::interact() {}
void EngineerPlayer::set_can_move(bool enabled) { can_move = enabled; }
bool EngineerPlayer::is_can_move() const { return can_move; }

} // namespace game
