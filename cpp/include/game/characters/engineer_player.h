#pragma once

#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class EngineerPlayer : public godot::CharacterBody3D {
	GDCLASS(EngineerPlayer, godot::CharacterBody3D);

	bool can_move = true;

protected:
	static void _bind_methods();

public:
	EngineerPlayer() = default;
	~EngineerPlayer() = default;

	void _ready() override;
	void _physics_process(double delta) override;

	void move_player(double delta);
	void interact();
	void set_can_move(bool enabled);
	bool is_can_move() const;
};

} // namespace game
