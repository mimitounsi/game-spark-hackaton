#pragma once

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class EngineerLevel : public godot::Node3D {
	GDCLASS(EngineerLevel, godot::Node3D);

	bool machine_ready = false;

protected:
	static void _bind_methods();

public:
	EngineerLevel() = default;
	~EngineerLevel() = default;

	void _ready() override;
	void _process(double delta) override;

	void build_level();
	void spawn_player();
	void spawn_robot_enemy();
	void open_wire_puzzle();
	void close_wire_puzzle(bool success);
	void handle_task(const godot::String &task_id);
	void restart_machine();
	void complete_level();
	void fail_level();
	void update_hud();
};

} // namespace game
