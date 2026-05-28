#include "game/characters/doctor_player.h"

using namespace godot;

namespace game {

void DoctorPlayer::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_can_move", "enabled"), &DoctorPlayer::set_can_move);
	ClassDB::bind_method(D_METHOD("is_can_move"), &DoctorPlayer::is_can_move);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "can_move"), "set_can_move", "is_can_move");
}

void DoctorPlayer::_ready() {}
void DoctorPlayer::_physics_process(double delta) { if (can_move) { move_player(delta); } }
void DoctorPlayer::move_player(double) {}
void DoctorPlayer::interact() {}
void DoctorPlayer::heal_target() {}
void DoctorPlayer::set_can_move(bool enabled) { can_move = enabled; }
bool DoctorPlayer::is_can_move() const { return can_move; }

} // namespace game
