#include "game/scenes/engineer_level.h"

using namespace godot;

namespace game {

void EngineerLevel::_bind_methods() {}

void EngineerLevel::_ready() {
	build_level();
	update_hud();
}

void EngineerLevel::_process(double) {}
void EngineerLevel::build_level() {}
void EngineerLevel::spawn_player() {}
void EngineerLevel::spawn_robot_enemy() {}
void EngineerLevel::open_wire_puzzle() {}
void EngineerLevel::close_wire_puzzle(bool success) { machine_ready = success; }
void EngineerLevel::handle_task(const String &) {}
void EngineerLevel::restart_machine() {}
void EngineerLevel::complete_level() {}
void EngineerLevel::fail_level() {}
void EngineerLevel::update_hud() {}

} // namespace game
