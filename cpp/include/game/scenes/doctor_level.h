#pragma once

#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class DoctorLevel : public godot::Node3D {
	GDCLASS(DoctorLevel, godot::Node3D);

	int required_supplies = 4;
	int required_patients = 4;

protected:
	static void _bind_methods();

public:
	DoctorLevel() = default;
	~DoctorLevel() = default;

	void _ready() override;
	void _process(double delta) override;

	void build_level();
	void spawn_player();
	void spawn_supplies();
	void spawn_patients();
	void collect_supply(int amount);
	void heal_patient(int patient_id);
	void open_gate();
	void complete_level();
	void fail_level();
	void update_hud();

	void set_required_supplies(int p_value);
	int get_required_supplies() const;
	void set_required_patients(int p_value);
	int get_required_patients() const;
};

} // namespace game
