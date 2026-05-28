#include "game/core/game_state.h"

using namespace godot;

namespace game {

void GameState::_bind_methods() {
	ClassDB::bind_method(D_METHOD("reset"), &GameState::reset);
	ClassDB::bind_method(D_METHOD("set_doctor_resources", "value"), &GameState::set_doctor_resources);
	ClassDB::bind_method(D_METHOD("get_doctor_resources"), &GameState::get_doctor_resources);
	ClassDB::bind_method(D_METHOD("set_convoy_resources", "value"), &GameState::set_convoy_resources);
	ClassDB::bind_method(D_METHOD("get_convoy_resources"), &GameState::get_convoy_resources);
	ClassDB::bind_method(D_METHOD("set_enemy_pressure", "value"), &GameState::set_enemy_pressure);
	ClassDB::bind_method(D_METHOD("get_enemy_pressure"), &GameState::get_enemy_pressure);
	ClassDB::bind_method(D_METHOD("set_engineer_win", "value"), &GameState::set_engineer_win);
	ClassDB::bind_method(D_METHOD("get_engineer_win"), &GameState::get_engineer_win);
}

void GameState::reset() {
	doctor_resources = 10;
	convoy_resources = 10;
	enemy_pressure = 1;
	engineer_win = false;
}

void GameState::set_doctor_resources(int value) { doctor_resources = value; }
int GameState::get_doctor_resources() const { return doctor_resources; }
void GameState::set_convoy_resources(int value) { convoy_resources = value; }
int GameState::get_convoy_resources() const { return convoy_resources; }
void GameState::set_enemy_pressure(int value) { enemy_pressure = value; }
int GameState::get_enemy_pressure() const { return enemy_pressure; }
void GameState::set_engineer_win(bool value) { engineer_win = value; }
bool GameState::get_engineer_win() const { return engineer_win; }

} // namespace game
