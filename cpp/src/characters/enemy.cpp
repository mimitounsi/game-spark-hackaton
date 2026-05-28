#include "game/characters/enemy.h"

using namespace godot;

namespace game {

void Enemy::_bind_methods() {
	ClassDB::bind_method(D_METHOD("take_damage", "amount"), &Enemy::take_damage);
}

void Enemy::_ready() {}
void Enemy::_physics_process(double delta) { chase_target(delta); }
void Enemy::set_target(Node3D *player) { target = player; }
void Enemy::chase_target(double) {}
void Enemy::attack_target() {}
void Enemy::take_damage(int amount) {
	health -= amount;
	if (health <= 0) {
		die();
	}
}
void Enemy::die() { queue_free(); }

} // namespace game
