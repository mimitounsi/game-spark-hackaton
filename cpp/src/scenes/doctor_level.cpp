#include "game/scenes/doctor_level.h"

using namespace godot;

namespace game {

void DoctorLevel::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_required_supplies", "value"), &DoctorLevel::set_required_supplies);
	ClassDB::bind_method(D_METHOD("get_required_supplies"), &DoctorLevel::get_required_supplies);
	ClassDB::bind_method(D_METHOD("set_required_patients", "value"), &DoctorLevel::set_required_patients);
	ClassDB::bind_method(D_METHOD("get_required_patients"), &DoctorLevel::get_required_patients);
	ADD_PROPERTY(PropertyInfo(Variant::INT, "required_supplies"), "set_required_supplies", "get_required_supplies");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "required_patients"), "set_required_patients", "get_required_patients");
}

void DoctorLevel::_ready() {
	build_level();
	update_hud();
}

void DoctorLevel::_process(double) {}
void DoctorLevel::build_level() {}
void DoctorLevel::spawn_player() {}
void DoctorLevel::spawn_supplies() {}
void DoctorLevel::spawn_patients() {}
void DoctorLevel::collect_supply(int) {}
void DoctorLevel::heal_patient(int) {}
void DoctorLevel::open_gate() {}
void DoctorLevel::complete_level() {}
void DoctorLevel::fail_level() {}
void DoctorLevel::update_hud() {}
void DoctorLevel::set_required_supplies(int p_value) { required_supplies = p_value; }
int DoctorLevel::get_required_supplies() const { return required_supplies; }
void DoctorLevel::set_required_patients(int p_value) { required_patients = p_value; }
int DoctorLevel::get_required_patients() const { return required_patients; }

} // namespace game
