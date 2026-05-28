#pragma once

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class GameState : public godot::Node {
	GDCLASS(GameState, godot::Node);

	int doctor_resources = 10;
	int convoy_resources = 10;
	int enemy_pressure = 1;
	bool engineer_win = false;

protected:
	static void _bind_methods();

public:
	GameState() = default;
	~GameState() = default;

	void reset();
	void set_doctor_resources(int value);
	int get_doctor_resources() const;
	void set_convoy_resources(int value);
	int get_convoy_resources() const;
	void set_enemy_pressure(int value);
	int get_enemy_pressure() const;
	void set_engineer_win(bool value);
	bool get_engineer_win() const;
};

} // namespace game
