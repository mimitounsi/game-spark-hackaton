#include "game/characters/soldier_player.h"

using namespace godot;

namespace game {

void SoldierPlayer::_bind_methods() {}

void SoldierPlayer::_ready() {}
void SoldierPlayer::_physics_process(double delta) { move_player(delta); }
void SoldierPlayer::move_player(double) {}
void SoldierPlayer::shoot() {}
void SoldierPlayer::reload() {}
void SoldierPlayer::take_damage(int) {}
void SoldierPlayer::add_ammo(int amount) { ammo += amount; }
void SoldierPlayer::add_score(int amount) { score += amount; }

} // namespace game
