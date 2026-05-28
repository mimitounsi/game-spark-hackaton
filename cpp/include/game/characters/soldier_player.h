#pragma once

#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class SoldierPlayer : public godot::CharacterBody3D {
	GDCLASS(SoldierPlayer, godot::CharacterBody3D);

	int ammo = 30;
	int score = 0;

protected:
	static void _bind_methods();

public:
	SoldierPlayer() = default;
	~SoldierPlayer() = default;

	void _ready() override;
	void _physics_process(double delta) override;

	void move_player(double delta);
	void shoot();
	void reload();
	void take_damage(int amount);
	void add_ammo(int amount);
	void add_score(int amount);
};

} // namespace game
