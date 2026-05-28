#pragma once

#include <godot_cpp/classes/area3d.hpp>
#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/classes/color_rect.hpp>
#include <godot_cpp/classes/control.hpp>
#include <godot_cpp/classes/label.hpp>
#include <godot_cpp/classes/marker3d.hpp>
#include <godot_cpp/classes/mesh_instance3d.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/static_body3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/templates/vector.hpp>

namespace game {

class SoldierLevel : public godot::Node3D {
	GDCLASS(SoldierLevel, godot::Node3D);

	godot::Node3D *world = nullptr;
	godot::Node3D *environment_root = nullptr;
	godot::Node3D *enemy_root = nullptr;
	godot::Node3D *pickup_root = nullptr;
	godot::Marker3D *player_spawn = nullptr;
	godot::StaticBody3D *bridge_blocker = nullptr;
	godot::Node3D *bridge_visual = nullptr;
	godot::Area3D *exit_zone = nullptr;
	godot::Area3D *magic_portal = nullptr;

	godot::Label *objective_label = nullptr;
	godot::Label *status_label = nullptr;
	godot::Label *weapon_label = nullptr;
	godot::Label *score_label = nullptr;
	godot::Label *help_label = nullptr;
	godot::ColorRect *overlay = nullptr;
	godot::Label *overlay_title = nullptr;
	godot::Label *overlay_subtitle = nullptr;
	godot::Camera3D *minimap_camera = nullptr;
	godot::Control *minimap_overlay = nullptr;

	godot::CharacterBody3D *player = nullptr;
	int remaining_enemies = 0;
	int crates_required = 3;
	int crates_collected = 0;
	bool bridge_ready = false;
	bool mission_complete = false;
	bool mission_failed = false;
	int convoy_integrity = 10;
	int last_player_health = 0;
	godot::Vector<godot::MeshInstance3D *> bridge_segments;

protected:
	static void _bind_methods();

public:
	SoldierLevel() = default;
	~SoldierLevel() = default;

	void _ready() override;
	void _process(double delta) override;

	void _on_exit_body_entered(godot::Node3D *body);
	void _on_portal_body_entered(godot::Node3D *body);
	void _on_pickup_collected(godot::String kind, int amount, godot::String weapon_name);
	void _on_enemy_died(int points);
	void _on_player_health_changed(int current, int maximum);
	void _on_weapon_changed(godot::String weapon_name, int damage, double range_value);
	void _on_player_ammo_changed(int current, int reserve);
	void _on_score_changed(int value);
	void _on_player_died();
	void _draw_minimap_overlay();
	void _hide_overlay_if_needed();
	void _change_to_engineer_scene();

	void build_level();
	void spawn_player();
	void spawn_enemies();
	void spawn_pickups();
	void spawn_pickup(const godot::String &kind, const godot::Vector3 &pos, int amount, const godot::String &weapon_name = "");
	void complete_bridge();
	void update_hud();
	void show_overlay(const godot::String &title, const godot::String &subtitle);
	void create_ground_plane();
	void create_river_zone();
	void create_bridge_progress_visuals();
	void update_bridge_visuals();
	void create_blocker(const godot::Vector3 &position, const godot::Vector3 &size);
	void place_scene(const godot::String &scene_path, godot::Node3D *parent, const godot::Vector3 &position, const godot::Vector3 &scale, double rotation_y_degrees = 0.0);
	godot::Vector2 world_to_minimap(const godot::Vector3 &world_pos, const godot::Vector3 &player_pos, const godot::Vector2 &center, double scale_units, double clamp_radius) const;
	godot::Object *get_game_state() const;
};

} // namespace game
