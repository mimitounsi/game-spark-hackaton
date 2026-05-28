#pragma once

#include <godot_cpp/classes/area3d.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class Pickup : public godot::Area3D {
	GDCLASS(Pickup, godot::Area3D);

	godot::String pickup_type = "generic";
	int amount = 1;

protected:
	static void _bind_methods();

public:
	Pickup() = default;
	~Pickup() = default;

	void _ready() override;

	void set_pickup_type(const godot::String &type);
	godot::String get_pickup_type() const;
	void set_amount(int value);
	int get_amount() const;
	void on_body_entered(godot::Node3D *body);
	void apply_to_player(godot::Node *player);
};

} // namespace game
