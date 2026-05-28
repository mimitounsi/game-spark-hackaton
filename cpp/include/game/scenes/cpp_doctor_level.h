#pragma once

#include <godot_cpp/classes/label.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace game {

class CppDoctorLevel : public godot::Node3D {
	GDCLASS(CppDoctorLevel, godot::Node3D);

	int required_supplies = 4;
	int required_patients = 4;
	godot::Label *debug_label = nullptr;

protected:
	static void _bind_methods();

public:
	CppDoctorLevel() = default;
	~CppDoctorLevel() = default;

	void _ready() override;

	void set_required_supplies(int p_value);
	int get_required_supplies() const;
	void set_required_patients(int p_value);
	int get_required_patients() const;
};

} // namespace game
