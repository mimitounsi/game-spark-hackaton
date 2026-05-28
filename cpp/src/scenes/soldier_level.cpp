#include "game/scenes/soldier_level.h"

#include <algorithm>

#include <godot_cpp/classes/base_material3d.hpp>
#include <godot_cpp/classes/box_mesh.hpp>
#include <godot_cpp/classes/box_shape3d.hpp>
#include <godot_cpp/classes/collision_shape3d.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/input.hpp>
#include <godot_cpp/classes/mesh_instance3d.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/packed_scene.hpp>
#include <godot_cpp/classes/plane_mesh.hpp>
#include <godot_cpp/classes/resource_loader.hpp>
#include <godot_cpp/classes/scene_tree.hpp>
#include <godot_cpp/classes/scene_tree_timer.hpp>
#include <godot_cpp/classes/standard_material3d.hpp>
#include <godot_cpp/classes/sub_viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/math.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace godot;

namespace {

static Ref<PackedScene> load_scene(const String &path) {
	return ResourceLoader::get_singleton()->load(path);
}

static bool object_alive(const Object *object) {
	return object != nullptr && ObjectDB::get_instance(object->get_instance_id()) != nullptr;
}

} // namespace

namespace game {

void SoldierLevel::_bind_methods() {
	ClassDB::bind_method(D_METHOD("_on_exit_body_entered", "body"), &SoldierLevel::_on_exit_body_entered);
	ClassDB::bind_method(D_METHOD("_on_portal_body_entered", "body"), &SoldierLevel::_on_portal_body_entered);
	ClassDB::bind_method(D_METHOD("_on_pickup_collected", "kind", "amount", "weapon_name"), &SoldierLevel::_on_pickup_collected);
	ClassDB::bind_method(D_METHOD("_on_enemy_died", "points"), &SoldierLevel::_on_enemy_died);
	ClassDB::bind_method(D_METHOD("_on_player_health_changed", "current", "maximum"), &SoldierLevel::_on_player_health_changed);
	ClassDB::bind_method(D_METHOD("_on_weapon_changed", "weapon_name", "damage", "range_value"), &SoldierLevel::_on_weapon_changed);
	ClassDB::bind_method(D_METHOD("_on_player_ammo_changed", "current", "reserve"), &SoldierLevel::_on_player_ammo_changed);
	ClassDB::bind_method(D_METHOD("_on_score_changed", "value"), &SoldierLevel::_on_score_changed);
	ClassDB::bind_method(D_METHOD("_on_player_died"), &SoldierLevel::_on_player_died);
	ClassDB::bind_method(D_METHOD("_draw_minimap_overlay"), &SoldierLevel::_draw_minimap_overlay);
	ClassDB::bind_method(D_METHOD("_hide_overlay_if_needed"), &SoldierLevel::_hide_overlay_if_needed);
	ClassDB::bind_method(D_METHOD("_change_to_engineer_scene"), &SoldierLevel::_change_to_engineer_scene);
}

void SoldierLevel::_ready() {
	world = Object::cast_to<Node3D>(get_node_or_null("World"));
	environment_root = Object::cast_to<Node3D>(get_node_or_null("World/Environment"));
	enemy_root = Object::cast_to<Node3D>(get_node_or_null("Enemies"));
	pickup_root = Object::cast_to<Node3D>(get_node_or_null("Pickups"));
	player_spawn = Object::cast_to<Marker3D>(get_node_or_null("PlayerSpawn"));
	bridge_blocker = Object::cast_to<StaticBody3D>(get_node_or_null("BridgeBlocker"));
	bridge_visual = Object::cast_to<Node3D>(get_node_or_null("BridgeVisual"));
	exit_zone = Object::cast_to<Area3D>(get_node_or_null("ExitZone"));
	magic_portal = Object::cast_to<Area3D>(get_node_or_null("MagicPortal"));

	objective_label = Object::cast_to<Label>(get_node_or_null("CanvasLayer/HUD/Panel/VBox/Objective"));
	status_label = Object::cast_to<Label>(get_node_or_null("CanvasLayer/HUD/Panel/VBox/Status"));
	weapon_label = Object::cast_to<Label>(get_node_or_null("CanvasLayer/HUD/Panel/VBox/Weapon"));
	score_label = Object::cast_to<Label>(get_node_or_null("CanvasLayer/HUD/Panel/VBox/Score"));
	help_label = Object::cast_to<Label>(get_node_or_null("CanvasLayer/HUD/Panel/VBox/Help"));
	overlay = Object::cast_to<ColorRect>(get_node_or_null("CanvasLayer/Overlay"));
	overlay_title = Object::cast_to<Label>(get_node_or_null("CanvasLayer/Overlay/Center/Panel/VBox/Title"));
	overlay_subtitle = Object::cast_to<Label>(get_node_or_null("CanvasLayer/Overlay/Center/Panel/VBox/Subtitle"));
	minimap_camera = Object::cast_to<Camera3D>(get_node_or_null("CanvasLayer/MinimapPanel/SubViewportContainer/SubViewport/MinimapCamera"));
	minimap_overlay = Object::cast_to<Control>(get_node_or_null("CanvasLayer/MinimapPanel/MarkerOverlay"));

	Object *game_state = get_game_state();
	if (game_state != nullptr) {
		Variant doctor_resources = game_state->get("doctor_resources");
		if (doctor_resources.get_type() == Variant::INT || doctor_resources.get_type() == Variant::FLOAT) {
			convoy_integrity = std::clamp((int)doctor_resources, 0, 10);
		}
	}

	build_level();
	create_bridge_progress_visuals();
	spawn_player();
	spawn_enemies();
	spawn_pickups();

	if (exit_zone != nullptr && !exit_zone->is_connected("body_entered", Callable(this, "_on_exit_body_entered"))) {
		exit_zone->connect("body_entered", Callable(this, "_on_exit_body_entered"));
	}
	if (magic_portal != nullptr && !magic_portal->is_connected("body_entered", Callable(this, "_on_portal_body_entered"))) {
		magic_portal->connect("body_entered", Callable(this, "_on_portal_body_entered"));
	}
	if (minimap_overlay != nullptr && !minimap_overlay->is_connected("draw", Callable(this, "_draw_minimap_overlay"))) {
		minimap_overlay->connect("draw", Callable(this, "_draw_minimap_overlay"));
	}
	if (minimap_camera != nullptr) {
		SubViewport *subviewport = Object::cast_to<SubViewport>(minimap_camera->get_viewport());
		if (subviewport != nullptr && get_viewport() != nullptr) {
			subviewport->set_world_3d(get_viewport()->get_world_3d());
		}
	}

	show_overlay(
		"PART 2 - The Soldier",
		"Escort the convoy through the ruined forest, survive the ambush, collect 3 wood bundles, build the bridge, then cross."
	);
	Ref<SceneTreeTimer> timer = get_tree()->create_timer(2.5);
	timer->connect("timeout", Callable(this, "_hide_overlay_if_needed"));
	update_hud();
}

void SoldierLevel::_process(double) {
	if (Input::get_singleton()->is_action_just_pressed("restart_level")) {
		get_tree()->reload_current_scene();
		return;
	}

	if (!object_alive(player)) {
		return;
	}

	if (minimap_camera != nullptr) {
		minimap_camera->set_global_position(player->get_global_position() + Vector3(0.0, 52.0, 0.0));
		minimap_camera->set_rotation(Vector3(Math::deg_to_rad(-90.0), 0.0, 0.0));
	}
	if (minimap_overlay != nullptr) {
		minimap_overlay->queue_redraw();
	}

	if (objective_label != nullptr) {
		if (mission_complete) {
			objective_label->set_text("Bridge secured. Reach the engineer with the convoy.");
		} else if (!bridge_ready) {
			objective_label->set_text("Collect wood for the bridge: " + String::num_int64(crates_collected) + " / " + String::num_int64(crates_required) + ".");
		} else {
			objective_label->set_text("The bridge is ready. Cross the river and escort the convoy out.");
		}
	}
}

void SoldierLevel::build_level() {
	const Vector3 large_scale(8.0, 8.0, 8.0);
	const Vector3 deco_scale(7.5, 7.5, 7.5);

	create_ground_plane();
	create_river_zone();

	const Vector<Vector3> ground_positions = {
		Vector3(0.0, 0.0, 0.0), Vector3(5.2, 0.0, -3.0), Vector3(-5.2, 0.0, -3.0),
		Vector3(10.4, 0.0, 0.0), Vector3(-10.4, 0.0, 0.0), Vector3(0.0, 0.0, 6.0),
		Vector3(5.2, 0.0, 9.0), Vector3(-5.2, 0.0, 9.0), Vector3(0.0, 0.0, 12.0),
		Vector3(10.4, 0.0, 6.0), Vector3(-10.4, 0.0, 6.0), Vector3(0.0, 0.0, 18.0)
	};
	for (int i = 0; i < ground_positions.size(); i++) {
		place_scene("res://assets/forest/gltf/tiles/base/hex_grass.gltf", environment_root, ground_positions[i] * 2.2 + Vector3(0.0, 0.0, 48.0), large_scale);
	}

	const Vector<Vector3> river_positions = {
		Vector3(0.0, 0.0, 98.0),
		Vector3(10.4, 0.0, 98.0),
		Vector3(-10.4, 0.0, 98.0),
		Vector3(5.2, 0.0, 92.0),
		Vector3(-5.2, 0.0, 92.0)
	};
	for (int i = 0; i < river_positions.size(); i++) {
		const String path = (i % 2 == 0)
				? "res://assets/forest/gltf/tiles/rivers/hex_river_A_curvy.gltf"
				: "res://assets/forest/gltf/tiles/rivers/hex_river_A.gltf";
		place_scene(path, environment_root, river_positions[i], large_scale);
	}

	place_scene("res://assets/forest/gltf/tiles/rivers/hex_river_crossing_A.gltf", environment_root, Vector3(0.0, 0.0, 92.0), large_scale);
	place_scene("res://assets/forest/gltf/buildings/neutral/building_dirt.gltf", environment_root, Vector3(-13.0, -0.05, 66.0), large_scale);
	place_scene("res://assets/forest/gltf/buildings/neutral/building_destroyed.gltf", environment_root, Vector3(11.0, -0.05, 80.0), large_scale);
	place_scene("res://assets/forest/gltf/buildings/neutral/building_destroyed.gltf", environment_root, Vector3(-18.0, -0.05, 116.0), large_scale, 90.0);

	const Vector<Vector3> tree_positions = {
		Vector3(-16.0, 0.0, 54.0), Vector3(-10.0, 0.0, 66.0), Vector3(14.0, 0.0, 60.0), Vector3(18.0, 0.0, 74.0),
		Vector3(-20.0, 0.0, 82.0), Vector3(20.0, 0.0, 88.0), Vector3(-14.0, 0.0, 108.0), Vector3(10.0, 0.0, 112.0),
		Vector3(18.0, 0.0, 122.0), Vector3(-18.0, 0.0, 128.0), Vector3(4.0, 0.0, 132.0), Vector3(-2.0, 0.0, 58.0)
	};
	for (int i = 0; i < tree_positions.size(); i++) {
		String path = "res://assets/forest/gltf/decoration/nature/trees_A_large.gltf";
		if (i % 3 == 1) {
			path = "res://assets/forest/gltf/decoration/nature/trees_B_medium.gltf";
		} else if (i % 3 == 2) {
			path = "res://assets/forest/gltf/decoration/nature/trees_A_small.gltf";
		}
		place_scene(path, environment_root, tree_positions[i], deco_scale);
		create_blocker(tree_positions[i] + Vector3(0.0, 1.8, 0.0), Vector3(3.0, 3.6, 3.0));
	}

	const double fence_values[] = { -12.0, -8.0, 8.0, 12.0 };
	for (double x : fence_values) {
		place_scene("res://assets/forest/gltf/buildings/neutral/fence_wood_straight.gltf", environment_root, Vector3(x, -0.08, 86.0), Vector3(8.0, 8.0, 8.0), 90.0);
	}

	create_blocker(Vector3(-30.0, 2.0, 95.0), Vector3(2.0, 4.0, 110.0));
	create_blocker(Vector3(30.0, 2.0, 95.0), Vector3(2.0, 4.0, 110.0));
	create_blocker(Vector3(0.0, 2.0, 42.0), Vector3(76.0, 4.0, 2.0));
	create_blocker(Vector3(0.0, 2.0, 146.0), Vector3(76.0, 4.0, 2.0));
}

void SoldierLevel::spawn_player() {
	Ref<PackedScene> soldier_scene = load_scene("res://scenes/soldier_player.tscn");
	if (soldier_scene.is_null()) {
		UtilityFunctions::push_warning("Soldier player scene could not be loaded.");
		return;
	}

	Node *instance = soldier_scene->instantiate();
	player = Object::cast_to<CharacterBody3D>(instance);
	if (player == nullptr) {
		UtilityFunctions::push_warning("Soldier player scene is not a CharacterBody3D.");
		memdelete(instance);
		return;
	}

	add_child(player);
	if (player_spawn != nullptr) {
		player->set_global_position(player_spawn->get_global_position());
	}
	Vector3 rotation_degrees = player->get_rotation_degrees();
	rotation_degrees.y = 0.0;
	player->set_rotation_degrees(rotation_degrees);

	player->connect("health_changed", Callable(this, "_on_player_health_changed"));
	player->connect("weapon_changed", Callable(this, "_on_weapon_changed"));
	player->connect("player_died", Callable(this, "_on_player_died"));
	player->connect("ammo_changed", Callable(this, "_on_player_ammo_changed"));
	player->connect("score_changed", Callable(this, "_on_score_changed"));

	last_player_health = (int)player->call("get_health");
}

void SoldierLevel::spawn_enemies() {
	Ref<PackedScene> enemy_scene = load_scene("res://scenes/forest_enemy.tscn");
	if (enemy_scene.is_null() || enemy_root == nullptr) {
		return;
	}

	const Vector<Vector3> positions = {
		Vector3(12.0, 0.0, 64.0),
		Vector3(-12.0, 0.0, 78.0),
		Vector3(14.0, 0.0, 86.0),
		Vector3(-14.0, 0.0, 92.0)
	};
	for (int i = 0; i < positions.size(); i++) {
		Node *enemy = enemy_scene->instantiate();
		Node3D *enemy_node = Object::cast_to<Node3D>(enemy);
		if (enemy_node == nullptr) {
			memdelete(enemy);
			continue;
		}
		enemy_root->add_child(enemy_node);
		enemy_node->set_global_position(positions[i]);
		enemy_node->connect("died", Callable(this, "_on_enemy_died"));
		remaining_enemies += 1;
	}
}

void SoldierLevel::spawn_pickups() {
	spawn_pickup("bridge_crate", Vector3(-15.0, 0.8, 62.0), 1);
	spawn_pickup("bridge_crate", Vector3(14.0, 0.8, 72.0), 1);
	spawn_pickup("bridge_crate", Vector3(-10.0, 0.8, 84.0), 1);
	spawn_pickup("ammo", Vector3(11.0, 0.8, 58.0), 18);
	spawn_pickup("ammo", Vector3(12.0, 0.8, 80.0), 24);
	spawn_pickup("health", Vector3(-12.0, 0.8, 76.0), 24);
	spawn_pickup("weapon", Vector3(2.5, 0.8, 68.0), 20, "Axe");
}

void SoldierLevel::spawn_pickup(const String &kind, const Vector3 &pos, int amount, const String &weapon_name) {
	Ref<PackedScene> pickup_scene = load_scene("res://scenes/forest_pickup.tscn");
	if (pickup_scene.is_null() || pickup_root == nullptr) {
		return;
	}

	Node *pickup = pickup_scene->instantiate();
	Node3D *pickup_node = Object::cast_to<Node3D>(pickup);
	if (pickup_node == nullptr) {
		memdelete(pickup);
		return;
	}

	pickup_root->add_child(pickup_node);
	pickup_node->set_position(pos);
	pickup->set("kind", kind);
	pickup->set("amount", amount);
	pickup->set("weapon_name", weapon_name);
	pickup->connect("collected", Callable(this, "_on_pickup_collected"));
}

void SoldierLevel::_on_pickup_collected(String kind, int amount, String weapon_name) {
	if (kind == "bridge_crate") {
		crates_collected += amount;
		update_bridge_visuals();
		if (crates_collected >= crates_required && !bridge_ready) {
			complete_bridge();
		}
	} else if (kind == "weapon") {
		show_overlay("Weapon cache", "Heavy gear found: " + weapon_name + " unlocked with extra supplies.");
		Ref<SceneTreeTimer> timer = get_tree()->create_timer(1.0);
		timer->connect("timeout", Callable(this, "_hide_overlay_if_needed"));
	}

	update_hud();
}

void SoldierLevel::complete_bridge() {
	bridge_ready = true;
	if (bridge_blocker != nullptr) {
		bridge_blocker->set_process_mode(Node::PROCESS_MODE_DISABLED);
		bridge_blocker->set_collision_layer(0);
		bridge_blocker->set_collision_mask(0);
	}
	show_overlay("Bridge objective complete", "The soldier finished the wooden bridge. Escort the convoy across the river.");
}

void SoldierLevel::_on_enemy_died(int) {
	remaining_enemies = std::max(remaining_enemies - 1, 0);
	update_hud();
}

void SoldierLevel::_on_player_health_changed(int current, int maximum) {
	if (current < last_player_health) {
		convoy_integrity = std::max(convoy_integrity - 1, 0);
	}
	last_player_health = current;
	if (status_label != nullptr) {
		status_label->set_text("Health: " + String::num_int64(current) + " / " + String::num_int64(maximum) +
							   " | Convoy: " + String::num_int64(convoy_integrity) + " / 10 | Enemies: " + String::num_int64(remaining_enemies));
	}
}

void SoldierLevel::_on_weapon_changed(String weapon_name, int damage, double range_value) {
	if (weapon_label != nullptr) {
		weapon_label->set_text("Weapon: " + weapon_name + " | Damage: " + String::num_int64(damage) + " | Range: " + String::num(range_value));
	}
}

void SoldierLevel::_on_player_ammo_changed(int current, int reserve) {
	if (score_label != nullptr) {
		score_label->set_text("Ammo: " + String::num_int64(current) + " | " + String::num_int64(reserve));
	}
}

void SoldierLevel::_on_score_changed(int value) {
	if (!object_alive(player) || score_label == nullptr) {
		return;
	}
	score_label->set_text("Score: " + String::num_int64(value) + " | Ammo: " + String(player->call("get_ammo_text")));
}

void SoldierLevel::_on_player_died() {
	mission_failed = true;

	Object *game_state = get_game_state();
	if (game_state != nullptr) {
		game_state->set("convoy_resources", 0);
		game_state->set("enemy_pressure", 3);
	}

	show_overlay("Mission failed", "The convoy was lost in the forest. Press R to restart.");
	Input::get_singleton()->set_mouse_mode(Input::MOUSE_MODE_VISIBLE);
}

void SoldierLevel::_on_exit_body_entered(Node3D *body) {
	if (body != player || mission_failed || !bridge_ready) {
		return;
	}

	mission_complete = true;

	Object *game_state = get_game_state();
	if (game_state != nullptr) {
		game_state->set("convoy_resources", convoy_integrity);
		if (convoy_integrity >= 7) {
			game_state->set("enemy_pressure", 1);
		} else if (convoy_integrity >= 4) {
			game_state->set("enemy_pressure", 2);
		} else {
			game_state->set("enemy_pressure", 3);
		}
	}

	const int score = object_alive(player) ? (int)player->call("get_score") : 0;
	show_overlay(
		"Part 2 complete",
		"Convoy survived the ruined forest. Resources delivered to the engineer: " + String::num_int64(convoy_integrity) +
				" / 10. Score: " + String::num_int64(score) + "."
	);
	Input::get_singleton()->set_mouse_mode(Input::MOUSE_MODE_VISIBLE);

	Ref<SceneTreeTimer> timer = get_tree()->create_timer(2.2);
	timer->connect("timeout", Callable(this, "_change_to_engineer_scene"));
}

void SoldierLevel::_on_portal_body_entered(Node3D *body) {
	if (body != player) {
		return;
	}
	_change_to_engineer_scene();
}

void SoldierLevel::update_hud() {
	if (object_alive(player)) {
		const int health = (int)player->call("get_health");
		const int max_health = (int)player->get("max_health");
		const String weapon_name = player->call("get_weapon_name");
		const int score = (int)player->call("get_score");
		const String ammo_text = player->call("get_ammo_text");

		if (status_label != nullptr) {
			status_label->set_text("Health: " + String::num_int64(health) + " / " + String::num_int64(max_health) +
								   " | Convoy: " + String::num_int64(convoy_integrity) + " / 10 | Enemies: " + String::num_int64(remaining_enemies));
		}
		if (weapon_label != nullptr) {
			weapon_label->set_text("Weapon: " + weapon_name);
		}
		if (score_label != nullptr) {
			score_label->set_text("Score: " + String::num_int64(score) + " | Ammo: " + ammo_text);
		}
	} else {
		if (status_label != nullptr) {
			status_label->set_text("Health: -- | Convoy: " + String::num_int64(convoy_integrity) + " / 10 | Enemies: " + String::num_int64(remaining_enemies));
		}
		if (weapon_label != nullptr) {
			weapon_label->set_text("Weapon: --");
		}
		if (score_label != nullptr) {
			score_label->set_text("Score: --");
		}
	}

	if (help_label != nullptr) {
		help_label->set_text("LMB attack | RMB aim | Shift run faster | Search crates for bridge, ammo and weapon supplies.");
	}
}

void SoldierLevel::show_overlay(const String &title, const String &subtitle) {
	if (overlay != nullptr) {
		overlay->set_visible(true);
	}
	if (overlay_title != nullptr) {
		overlay_title->set_text(title);
	}
	if (overlay_subtitle != nullptr) {
		overlay_subtitle->set_text(subtitle);
	}
}

void SoldierLevel::_draw_minimap_overlay() {
	if (!object_alive(player) || minimap_overlay == nullptr) {
		return;
	}

	Rect2 rect = minimap_overlay->get_rect();
	Vector2 center = rect.get_size() * 0.5;
	const double pixels_per_unit = 2.0;
	const double half_range = std::min(rect.get_size().x, rect.get_size().y) * 0.5 - 14.0;
	const Vector3 player_pos = player->get_global_position();

	minimap_overlay->draw_circle(center, 5.0, Color(0.25, 0.95, 1.0, 1.0));

	const Vector3 player_rotation = player->get_rotation();
	Vector2 facing(-Math::sin(player_rotation.y), -Math::cos(player_rotation.y));
	Vector2 arrow_tip = center + facing * 12.0;
	Vector2 perp(-facing.y, facing.x);
	PackedVector2Array triangle;
	triangle.push_back(arrow_tip);
	triangle.push_back(center - facing * 4.0 + perp * 4.5);
	triangle.push_back(center - facing * 4.0 - perp * 4.5);
	minimap_overlay->draw_colored_polygon(triangle, Color(0.9, 1.0, 1.0, 0.95));

	Array enemies = get_tree()->get_nodes_in_group("soldier_enemy");
	for (int i = 0; i < enemies.size(); i++) {
		Node3D *enemy = Object::cast_to<Node3D>(enemies[i]);
		if (!object_alive(enemy)) {
			continue;
		}
		Vector2 pos = world_to_minimap(enemy->get_global_position(), player_pos, center, pixels_per_unit, half_range);
		minimap_overlay->draw_circle(pos, 4.0, Color(1.0, 0.2, 0.16, 0.95));
	}

	if (pickup_root != nullptr) {
		Array pickups = pickup_root->get_children();
		for (int i = 0; i < pickups.size(); i++) {
			Node *pickup = Object::cast_to<Node>(pickups[i]);
			Node3D *pickup_node = Object::cast_to<Node3D>(pickup);
			if (pickup == nullptr || pickup_node == nullptr || !object_alive(pickup_node)) {
				continue;
			}
			Vector2 marker_pos = world_to_minimap(pickup_node->get_global_position(), player_pos, center, pixels_per_unit, half_range);
			String kind = pickup->get("kind");
			Color color(1.0, 0.78, 0.2, 0.95);
			if (kind == "bridge_crate") {
				color = Color(0.72, 0.46, 0.2, 0.95);
			} else if (kind == "weapon") {
				color = Color(0.24, 0.65, 1.0, 0.95);
			} else if (kind == "health") {
				color = Color(0.22, 0.95, 0.4, 0.95);
			}
			minimap_overlay->draw_rect(Rect2(marker_pos - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), color, true);
		}
	}

	if (exit_zone != nullptr) {
		Vector2 exit_pos = world_to_minimap(exit_zone->get_global_position(), player_pos, center, pixels_per_unit, half_range);
		minimap_overlay->draw_circle(exit_pos, 5.0, Color(0.95, 0.94, 0.35, 0.95));
	}

	if (object_alive(magic_portal)) {
		Vector2 portal_pos = world_to_minimap(magic_portal->get_global_position(), player_pos, center, pixels_per_unit, half_range);
		const double d = 7.0;
		PackedVector2Array diamond;
		diamond.push_back(portal_pos + Vector2(0.0, -d));
		diamond.push_back(portal_pos + Vector2(d, 0.0));
		diamond.push_back(portal_pos + Vector2(0.0, d));
		diamond.push_back(portal_pos + Vector2(-d, 0.0));
		minimap_overlay->draw_colored_polygon(diamond, Color(0.1, 1.0, 0.45, 1.0));
	}

	if (!bridge_ready && bridge_blocker != nullptr) {
		Vector2 bridge_pos = world_to_minimap(bridge_blocker->get_global_position(), player_pos, center, pixels_per_unit, half_range);
		minimap_overlay->draw_circle(bridge_pos, 5.0, Color(1.0, 0.58, 0.15, 0.95));
	}
}

Vector2 SoldierLevel::world_to_minimap(const Vector3 &world_pos, const Vector3 &player_pos, const Vector2 &center, double scale_units, double clamp_radius) const {
	Vector2 delta((world_pos.x - player_pos.x) * scale_units, (world_pos.z - player_pos.z) * scale_units);
	if (delta.length() > clamp_radius) {
		delta = delta.normalized() * clamp_radius;
	}
	return center + delta;
}

void SoldierLevel::place_scene(const String &scene_path, Node3D *parent, const Vector3 &position, const Vector3 &scale, double rotation_y_degrees) {
	if (parent == nullptr) {
		return;
	}
	Ref<PackedScene> scene = load_scene(scene_path);
	if (scene.is_null()) {
		return;
	}

	Node3D *instance = Object::cast_to<Node3D>(scene->instantiate());
	if (instance == nullptr) {
		return;
	}
	parent->add_child(instance);
	instance->set_position(position);
	instance->set_scale(scale);
	Vector3 rotation = instance->get_rotation_degrees();
	rotation.y = rotation_y_degrees;
	instance->set_rotation_degrees(rotation);
}

void SoldierLevel::create_blocker(const Vector3 &position, const Vector3 &size) {
	StaticBody3D *body = memnew(StaticBody3D);
	body->set_position(position);
	add_child(body);

	CollisionShape3D *collision = memnew(CollisionShape3D);
	Ref<BoxShape3D> shape;
	shape.instantiate();
	shape->set_size(size);
	collision->set_shape(shape);
	body->add_child(collision);
}

void SoldierLevel::create_ground_plane() {
	Ref<StandardMaterial3D> material;
	material.instantiate();
	material->set_albedo(Color(0.16, 0.22, 0.17, 1.0));
	material->set_roughness(0.96);

	MeshInstance3D *mesh_instance = memnew(MeshInstance3D);
	Ref<PlaneMesh> mesh;
	mesh.instantiate();
	mesh->set_size(Vector2(120.0, 120.0));
	mesh_instance->set_mesh(mesh);
	mesh_instance->set_material_override(material);
	mesh_instance->set_position(Vector3(0.0, -0.02, 94.0));
	add_child(mesh_instance);

	StaticBody3D *body = memnew(StaticBody3D);
	body->set_position(Vector3(0.0, -1.0, 94.0));
	add_child(body);

	CollisionShape3D *collision = memnew(CollisionShape3D);
	Ref<BoxShape3D> shape;
	shape.instantiate();
	shape->set_size(Vector3(120.0, 2.0, 120.0));
	collision->set_shape(shape);
	body->add_child(collision);
}

void SoldierLevel::create_river_zone() {
	Ref<StandardMaterial3D> abyss_material;
	abyss_material.instantiate();
	abyss_material->set_albedo(Color(0.02, 0.05, 0.08, 1.0));
	abyss_material->set_emission(Color(0.01, 0.03, 0.05, 1.0));
	abyss_material->set_emission_energy_multiplier(0.35);
	abyss_material->set_roughness(1.0);

	MeshInstance3D *abyss = memnew(MeshInstance3D);
	Ref<BoxMesh> abyss_mesh;
	abyss_mesh.instantiate();
	abyss_mesh->set_size(Vector3(34.0, 10.0, 22.0));
	abyss->set_mesh(abyss_mesh);
	abyss->set_material_override(abyss_material);
	abyss->set_position(Vector3(0.0, -4.6, 96.0));
	add_child(abyss);

	Ref<StandardMaterial3D> mist_material;
	mist_material.instantiate();
	mist_material->set_albedo(Color(0.05, 0.09, 0.1, 0.42));
	mist_material->set_emission(Color(0.02, 0.05, 0.06, 1.0));
	mist_material->set_emission_energy_multiplier(0.45);
	mist_material->set_shading_mode(BaseMaterial3D::SHADING_MODE_UNSHADED);
	mist_material->set_transparency(BaseMaterial3D::TRANSPARENCY_ALPHA);

	const double mist_heights[] = { -2.6, -4.2 };
	for (double y : mist_heights) {
		MeshInstance3D *mist = memnew(MeshInstance3D);
		Ref<PlaneMesh> mist_mesh;
		mist_mesh.instantiate();
		mist_mesh->set_size(Vector2(28.0, 18.0));
		mist->set_mesh(mist_mesh);
		mist->set_material_override(mist_material);
		mist->set_position(Vector3(0.0, y, 96.0));
		mist->set_rotation_degrees(Vector3(-90.0, 0.0, 0.0));
		add_child(mist);
	}

	Ref<StandardMaterial3D> water_material;
	water_material.instantiate();
	water_material->set_albedo(Color(0.08, 0.28, 0.36, 0.92));
	water_material->set_emission(Color(0.04, 0.18, 0.24, 1.0));
	water_material->set_emission_energy_multiplier(0.55);
	water_material->set_roughness(0.08);
	water_material->set_metallic(0.05);
	water_material->set_transparency(BaseMaterial3D::TRANSPARENCY_ALPHA);

	MeshInstance3D *water = memnew(MeshInstance3D);
	Ref<PlaneMesh> water_mesh;
	water_mesh.instantiate();
	water_mesh->set_size(Vector2(42.0, 28.0));
	water->set_mesh(water_mesh);
	water->set_material_override(water_material);
	water->set_position(Vector3(0.0, 0.22, 96.0));
	add_child(water);

	Ref<StandardMaterial3D> wall_material;
	wall_material.instantiate();
	wall_material->set_albedo(Color(0.24, 0.2, 0.16, 1.0));
	wall_material->set_roughness(0.98);

	const double wall_sides[] = { -17.2, 17.2 };
	for (double side_x : wall_sides) {
		MeshInstance3D *wall = memnew(MeshInstance3D);
		Ref<BoxMesh> wall_mesh;
		wall_mesh.instantiate();
		wall_mesh->set_size(Vector3(1.2, 8.0, 24.0));
		wall->set_mesh(wall_mesh);
		wall->set_material_override(wall_material);
		wall->set_position(Vector3(side_x, -2.5, 96.0));
		add_child(wall);
	}

	Ref<StandardMaterial3D> cliff_material;
	cliff_material.instantiate();
	cliff_material->set_albedo(Color(0.17, 0.14, 0.12, 1.0));
	cliff_material->set_roughness(1.0);

	const double cliff_z[] = { 90.0, 102.0 };
	for (double z : cliff_z) {
		MeshInstance3D *cliff = memnew(MeshInstance3D);
		Ref<BoxMesh> cliff_mesh;
		cliff_mesh.instantiate();
		cliff_mesh->set_size(Vector3(34.0, 8.0, 1.8));
		cliff->set_mesh(cliff_mesh);
		cliff->set_material_override(cliff_material);
		cliff->set_position(Vector3(0.0, -2.7, z));
		add_child(cliff);
	}

	Ref<StandardMaterial3D> bank_material;
	bank_material.instantiate();
	bank_material->set_albedo(Color(0.34, 0.27, 0.18, 1.0));
	bank_material->set_roughness(0.98);

	MeshInstance3D *north_bank = memnew(MeshInstance3D);
	Ref<BoxMesh> north_mesh;
	north_mesh.instantiate();
	north_mesh->set_size(Vector3(44.0, 1.0, 6.0));
	north_bank->set_mesh(north_mesh);
	north_bank->set_material_override(bank_material);
	north_bank->set_position(Vector3(0.0, 0.48, 84.5));
	add_child(north_bank);

	MeshInstance3D *south_bank = memnew(MeshInstance3D);
	Ref<BoxMesh> south_mesh;
	south_mesh.instantiate();
	south_mesh->set_size(Vector3(44.0, 1.0, 6.0));
	south_bank->set_mesh(south_mesh);
	south_bank->set_material_override(bank_material);
	south_bank->set_position(Vector3(0.0, 0.48, 107.5));
	add_child(south_bank);

	Ref<StandardMaterial3D> lip_material;
	lip_material.instantiate();
	lip_material->set_albedo(Color(0.46, 0.38, 0.28, 1.0));
	lip_material->set_roughness(0.96);

	const double lip_z[] = { 88.9, 103.1 };
	for (double z : lip_z) {
		MeshInstance3D *lip = memnew(MeshInstance3D);
		Ref<BoxMesh> lip_mesh;
		lip_mesh.instantiate();
		lip_mesh->set_size(Vector3(34.0, 1.2, 1.5));
		lip->set_mesh(lip_mesh);
		lip->set_material_override(lip_material);
		lip->set_position(Vector3(0.0, -0.2, z));
		add_child(lip);
	}

	Ref<StandardMaterial3D> ruin_material;
	ruin_material.instantiate();
	ruin_material->set_albedo(Color(0.38, 0.24, 0.11, 1.0));
	ruin_material->set_roughness(0.94);

	MeshInstance3D *broken_left = memnew(MeshInstance3D);
	Ref<BoxMesh> broken_left_mesh;
	broken_left_mesh.instantiate();
	broken_left_mesh->set_size(Vector3(8.0, 0.55, 3.5));
	broken_left->set_mesh(broken_left_mesh);
	broken_left->set_material_override(ruin_material);
	broken_left->set_position(Vector3(-10.5, 1.0, 95.2));
	broken_left->set_rotation_degrees(Vector3(0.0, 12.0, -18.0));
	add_child(broken_left);

	MeshInstance3D *broken_right = memnew(MeshInstance3D);
	Ref<BoxMesh> broken_right_mesh;
	broken_right_mesh.instantiate();
	broken_right_mesh->set_size(Vector3(8.0, 0.55, 3.5));
	broken_right->set_mesh(broken_right_mesh);
	broken_right->set_material_override(ruin_material);
	broken_right->set_position(Vector3(10.8, 0.92, 96.8));
	broken_right->set_rotation_degrees(Vector3(0.0, -15.0, 16.0));
	add_child(broken_right);

	const Vector<Vector3> support_positions = {
		Vector3(-13.4, -0.8, 95.4),
		Vector3(13.6, -0.9, 96.6)
	};
	for (int i = 0; i < support_positions.size(); i++) {
		MeshInstance3D *support = memnew(MeshInstance3D);
		Ref<BoxMesh> support_mesh;
		support_mesh.instantiate();
		support_mesh->set_size(Vector3(0.65, 3.2, 0.65));
		support->set_mesh(support_mesh);
		support->set_material_override(ruin_material);
		support->set_position(support_positions[i]);
		support->set_rotation_degrees(Vector3(0.0, 0.0, support_positions[i].x < 0.0 ? 18.0 : -18.0));
		add_child(support);
	}

	Ref<StandardMaterial3D> foam_material;
	foam_material.instantiate();
	foam_material->set_albedo(Color(0.82, 0.94, 0.96, 0.68));
	foam_material->set_emission(Color(0.68, 0.88, 0.92, 1.0));
	foam_material->set_emission_energy_multiplier(0.7);
	foam_material->set_shading_mode(BaseMaterial3D::SHADING_MODE_UNSHADED);
	foam_material->set_transparency(BaseMaterial3D::TRANSPARENCY_ALPHA);

	const double foam_z[] = { 89.8, 102.2 };
	for (double z : foam_z) {
		MeshInstance3D *foam = memnew(MeshInstance3D);
		Ref<PlaneMesh> foam_mesh;
		foam_mesh.instantiate();
		foam_mesh->set_size(Vector2(36.0, 2.0));
		foam->set_mesh(foam_mesh);
		foam->set_material_override(foam_material);
		foam->set_position(Vector3(0.0, 0.26, z));
		add_child(foam);
	}
}

void SoldierLevel::create_bridge_progress_visuals() {
	bridge_segments.clear();
	if (bridge_visual == nullptr) {
		return;
	}

	Ref<StandardMaterial3D> wood_material;
	wood_material.instantiate();
	wood_material->set_albedo(Color(0.54, 0.34, 0.16, 1.0));
	wood_material->set_roughness(0.94);

	const Vector<Vector3> segment_positions = {
		Vector3(0.0, 1.08, -4.0),
		Vector3(0.0, 1.08, 0.0),
		Vector3(0.0, 1.08, 4.0)
	};

	for (int i = 0; i < segment_positions.size(); i++) {
		const Vector3 pos = segment_positions[i];

		MeshInstance3D *center = memnew(MeshInstance3D);
		Ref<BoxMesh> center_mesh;
		center_mesh.instantiate();
		center_mesh->set_size(Vector3(8.0, 0.5, 3.4));
		center->set_mesh(center_mesh);
		center->set_material_override(wood_material);
		center->set_position(pos);
		center->set_visible(false);
		bridge_visual->add_child(center);
		bridge_segments.push_back(center);

		MeshInstance3D *left_log = memnew(MeshInstance3D);
		Ref<BoxMesh> left_mesh;
		left_mesh.instantiate();
		left_mesh->set_size(Vector3(0.6, 1.6, 3.5));
		left_log->set_mesh(left_mesh);
		left_log->set_material_override(wood_material);
		left_log->set_position(pos + Vector3(-3.0, -0.82, 0.0));
		left_log->set_visible(false);
		bridge_visual->add_child(left_log);
		bridge_segments.push_back(left_log);

		MeshInstance3D *right_log = memnew(MeshInstance3D);
		Ref<BoxMesh> right_mesh;
		right_mesh.instantiate();
		right_mesh->set_size(Vector3(0.6, 1.6, 3.5));
		right_log->set_mesh(right_mesh);
		right_log->set_material_override(wood_material);
		right_log->set_position(pos + Vector3(3.0, -0.82, 0.0));
		right_log->set_visible(false);
		bridge_visual->add_child(right_log);
		bridge_segments.push_back(right_log);
	}
}

void SoldierLevel::update_bridge_visuals() {
	const int completed_sections = std::min(crates_collected, crates_required);
	for (int i = 0; i < bridge_segments.size(); i++) {
		if (bridge_segments[i] == nullptr) {
			continue;
		}
		const int section_index = i / 3;
		bridge_segments[i]->set_visible(section_index < completed_sections);
	}
}

void SoldierLevel::_hide_overlay_if_needed() {
	if (!mission_failed && !mission_complete && overlay != nullptr) {
		overlay->set_visible(false);
	}
}

void SoldierLevel::_change_to_engineer_scene() {
	if (get_tree() != nullptr) {
		get_tree()->change_scene_to_file("res://scenes/engineer_scene.tscn");
	}
}

Object *SoldierLevel::get_game_state() const {
	return Object::cast_to<Object>(const_cast<SoldierLevel *>(this)->get_node_or_null("/root/GameState"));
}

} // namespace game
