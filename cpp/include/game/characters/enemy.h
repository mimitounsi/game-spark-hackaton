#pragma once

#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class Enemy : public godot::CharacterBody3D {
	GDCLASS(Enemy, godot::CharacterBody3D);

	int health = 100;
	godot::Node3D *target = nullptr;

protected:
	static void _bind_methods();

public:
	Enemy() = default;
	~Enemy() = default;

	void _ready() override;
	void _physics_process(double delta) override;

	void set_target(godot::Node3D *player);
	void chase_target(double delta);
	void attack_target();
	void take_damage(int amount);
	void die();
};

} // namespace game
