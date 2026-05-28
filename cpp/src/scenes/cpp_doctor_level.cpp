#include "game/scenes/cpp_doctor_level.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace game {

void CppDoctorLevel::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_required_supplies", "value"), &CppDoctorLevel::set_required_supplies);
	ClassDB::bind_method(D_METHOD("get_required_supplies"), &CppDoctorLevel::get_required_supplies);
	ClassDB::bind_method(D_METHOD("set_required_patients", "value"), &CppDoctorLevel::set_required_patients);
	ClassDB::bind_method(D_METHOD("get_required_patients"), &CppDoctorLevel::get_required_patients);

	ADD_PROPERTY(PropertyInfo(Variant::INT, "required_supplies"), "set_required_supplies", "get_required_supplies");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "required_patients"), "set_required_patients", "get_required_patients");
}

void CppDoctorLevel::_ready() {
	debug_label = Object::cast_to<Label>(get_node_or_null("CanvasLayer/HUD/Panel/VBoxContainer/Objective"));
	if (debug_label != nullptr) {
		debug_label->set_text("CppDoctorLevel ready: collect " + String::num_int64(required_supplies) +
							  " supplies and save " + String::num_int64(required_patients) + " patients.");
	}
}

void CppDoctorLevel::set_required_supplies(int p_value) {
	required_supplies = p_value;
}

int CppDoctorLevel::get_required_supplies() const {
	return required_supplies;
}

void CppDoctorLevel::set_required_patients(int p_value) {
	required_patients = p_value;
}

int CppDoctorLevel::get_required_patients() const {
	return required_patients;
}

} // namespace game
