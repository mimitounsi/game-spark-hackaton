#include "game/objects/pickup.h"

using namespace godot;

namespace game {

void Pickup::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_pickup_type", "type"), &Pickup::set_pickup_type);
	ClassDB::bind_method(D_METHOD("get_pickup_type"), &Pickup::get_pickup_type);
	ClassDB::bind_method(D_METHOD("set_amount", "value"), &Pickup::set_amount);
	ClassDB::bind_method(D_METHOD("get_amount"), &Pickup::get_amount);
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "pickup_type"), "set_pickup_type", "get_pickup_type");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "amount"), "set_amount", "get_amount");
}

void Pickup::_ready() {}
void Pickup::set_pickup_type(const String &type) { pickup_type = type; }
String Pickup::get_pickup_type() const { return pickup_type; }
void Pickup::set_amount(int value) { amount = value; }
int Pickup::get_amount() const { return amount; }
void Pickup::on_body_entered(Node3D *) {}
void Pickup::apply_to_player(Node *) {}

} // namespace game
