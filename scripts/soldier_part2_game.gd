#include "soldier_forest_level.h"

#include <godot_cpp/classes/base_material3d.hpp>
#include <godot_cpp/classes/box_mesh.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/font.hpp>
#include <godot_cpp/classes/scene_tree.hpp>
#include <godot_cpp/classes/scene_tree_timer.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/node_path.hpp>

using namespace godot;

void SoldierForestLevel::_bind_methods() {
    ClassDB::bind_method(D_METHOD("_process", "delta"), &SoldierForestLevel::_process);

    ClassDB::bind_method(D_METHOD("on_pickup_collected", "kind", "amount", "weapon_name"), &SoldierForestLevel::on_pickup_collected);
    ClassDB::bind_method(D_METHOD("on_enemy_died", "points"), &SoldierForestLevel::on_enemy_died);
    ClassDB::bind_method(D_METHOD("on_player_health_changed", "current", "maximum"), &SoldierForestLevel::on_player_health_changed);
    ClassDB::bind_method(D_METHOD("on_weapon_changed", "weapon_name", "damage", "range_value"), &SoldierForestLevel::on_weapon_changed);
    ClassDB::bind_method(D_METHOD("on_player_ammo_changed", "current", "reserve"), &SoldierForestLevel::on_player_ammo_changed);
    ClassDB::bind_method(D_METHOD("on_score_changed", "value"), &SoldierForestLevel::on_score_changed);
    ClassDB::bind_method(D_METHOD("on_player_died"), &SoldierForestLevel::on_player_died);
    ClassDB::bind_method(D_METHOD("on_exit_body_entered", "body"), &SoldierForestLevel::on_exit_body_entered);
    ClassDB::bind_method(D_METHOD("draw_minimap_overlay"), &SoldierForestLevel::draw_minimap_overlay);
    ClassDB::bind_method(D_METHOD("on_portal_body_entered", "body"), &SoldierForestLevel::on_portal_body_entered);
}

SoldierForestLevel::SoldierForestLevel() {
    ResourceLoader *rl = ResourceLoader::get_singleton();

    SOLDIER_SCENE = rl->load("res://scenes/soldier_player.tscn");
    ENEMY_SCENE = rl->load("res://scenes/forest_enemy.tscn");
    PICKUP_SCENE = rl->load("res://scenes/forest_pickup.tscn");

    FOREST_TILE = rl->load("res://assets/forest/gltf/tiles/base/hex_grass.gltf");
    FOREST_TREE_A = rl->load("res://assets/forest/gltf/decoration/nature/trees_A_large.gltf");
    FOREST_TREE_B = rl->load("res://assets/forest/gltf/decoration/nature/trees_B_medium.gltf");
    FOREST_TREE_C = rl->load("res://assets/forest/gltf/decoration/nature/trees_A_small.gltf");
    RIVER_TILE = rl->load("res://assets/forest/gltf/tiles/rivers/hex_river_A.gltf");
    RIVER_CURVE = rl->load("res://assets/forest/gltf/tiles/rivers/hex_river_A_curvy.gltf");
    RIVER_CROSSING = rl->load("res://assets/forest/gltf/tiles/rivers/hex_river_crossing_A.gltf");
    DESTROYED_SCENE = rl->load("res://assets/forest/gltf/buildings/neutral/building_destroyed.gltf");
    DIRT_SCENE = rl->load("res://assets/forest/gltf/buildings/neutral/building_dirt.gltf");
    FENCE_SCENE = rl->load("res://assets/forest/gltf/buildings/neutral/fence_wood_straight.gltf");
}

void SoldierForestLevel::_ready() {
    world = Object::cast_to<Node3D>(get_node("World"));
    environment_root = Object::cast_to<Node3D>(get_node("World/Environment"));
    enemy_root = Object::cast_to<Node3D>(get_node("Enemies"));
    pickup_root = Object::cast_to<Node3D>(get_node("Pickups"));
    player_spawn = Object::cast_to<Marker3D>(get_node("PlayerSpawn"));
    bridge_blocker = Object::cast_to<StaticBody3D>(get_node("BridgeBlocker"));
    bridge_visual = Object::cast_to<Node3D>(get_node("BridgeVisual"));
    exit_zone = Object::cast_to<Area3D>(get_node("ExitZone"));
    magic_portal = Object::cast_to<Area3D>(get_node("MagicPortal"));

    objective_label = Object::cast_to<Label>(get_node("CanvasLayer/HUD/Panel/VBox/Objective"));
    status_label = Object::cast_to<Label>(get_node("CanvasLayer/HUD/Panel/VBox/Status"));
    weapon_label = Object::cast_to<Label>(get_node("CanvasLayer/HUD/Panel/VBox/Weapon"));
    score_label = Object::cast_to<Label>(get_node("CanvasLayer/HUD/Panel/VBox/Score"));
    help_label = Object::cast_to<Label>(get_node("CanvasLayer/HUD/Panel/VBox/Help"));
    overlay = Object::cast_to<ColorRect>(get_node("CanvasLayer/Overlay"));
    overlay_title = Object::cast_to<Label>(get_node("CanvasLayer/Overlay/Center/Panel/VBox/Title"));
    overlay_subtitle = Object::cast_to<Label>(get_node("CanvasLayer/Overlay/Center/Panel/VBox/Subtitle"));
    minimap_camera = Object::cast_to<Camera3D>(get_node("CanvasLayer/MinimapPanel/SubViewportContainer/SubViewport/MinimapCamera"));
    minimap_overlay = Object::cast_to<Control>(get_node("CanvasLayer/MinimapPanel/MarkerOverlay"));

    // TODO: replace with your real C++ GameState singleton if you have one.
    convoy_integrity = 10;

    build_forest();
    create_bridge_progress_visuals();
    spawn_player();
    spawn_enemies();
    spawn_pickups();

    if (exit_zone) {
        exit_zone->connect("body_entered", Callable(this, "on_exit_body_entered"));
    }
    if (magic_portal) {
        magic_portal->connect("body_entered", Callable(this, "on_portal_body_entered"));
    }
    if (minimap_overlay) {
        minimap_overlay->connect("draw", Callable(this, "draw_minimap_overlay"));
    }

    SubViewport *subvp = Object::cast_to<SubViewport>(minimap_camera->get_viewport());
    if (subvp != nullptr) {
        subvp->set_world_3d(get_viewport()->get_world_3d());
    }

    show_overlay(
        "PART 2 - The Soldier",
        String("Escort the convoy through the ruined forest, survive the ambush, collect ") +
            String::num_int64(crates_required) +
            " wood bundles, build the bridge, then cross."
    );

    Ref<SceneTreeTimer> timer = get_tree()->create_timer(2.5);
    timer->connect("timeout", Callable([this]() {
        if (!mission_failed && !mission_complete && overlay) {
            overlay->set_visible(false);
        }
        update_hud();
    }));
}

void SoldierForestLevel::_process(double delta) {
    if (Input::get_singleton()->is_action_just_pressed("restart_level")) {
        get_tree()->reload_current_scene();
    }

    if (!player || !Object::is_instance_valid(player)) {
        return;
    }

    minimap_camera->set_global_position(player->get_global_position() + Vector3(0.0, 52.0, 0.0));
    minimap_camera->set_rotation(Vector3(Math::deg_to_rad(-90.0), 0.0, 0.0));

    if (minimap_overlay) {
        minimap_overlay->queue_redraw();
    }

    if (mission_complete) {
        objective_label->set_text("Bridge secured. Reach the engineer with the convoy.");
    } else if (!bridge_ready) {
        objective_label->set_text(
            "Collect wood for the bridge: " +
            String::num_int64(crates_collected) + " / " +
            String::num_int64(crates_required) + "."
        );
    } else {
        objective_label->set_text("The bridge is ready. Cross the river and escort the convoy out.");
    }
}

void SoldierForestLevel::build_forest() {
    Vector3 large_scale(8.0, 8.0, 8.0);
    Vector3 deco_scale(7.5, 7.5, 7.5);

    create_ground_plane();
    create_river_zone();

    PackedVector3Array ground_positions = {
        Vector3(0, 0, 0), Vector3(5.2, 0, -3.0), Vector3(-5.2, 0, -3.0),
        Vector3(10.4, 0, 0), Vector3(-10.4, 0, 0), Vector3(0, 0, 6.0),
        Vector3(5.2, 0, 9.0), Vector3(-5.2, 0, 9.0), Vector3(0, 0, 12.0),
        Vector3(10.4, 0, 6.0), Vector3(-10.4, 0, 6.0), Vector3(0, 0, 18.0)
    };

    for (int i = 0; i < ground_positions.size(); i++) {
        place_scene(FOREST_TILE, environment_root, ground_positions[i] * 2.2 + Vector3(0.0, 0.0, 48.0), large_scale);
    }

    PackedVector3Array river_positions = {
        Vector3(0.0, 0.0, 98.0),
        Vector3(10.4, 0.0, 98.0),
        Vector3(-10.4, 0.0, 98.0),
        Vector3(5.2, 0.0, 92.0),
        Vector3(-5.2, 0.0, 92.0)
    };

    for (int i = 0; i < river_positions.size(); i++) {
        Ref<PackedScene> river_scene = (i % 2 == 0) ? RIVER_CURVE : RIVER_TILE;
        place_scene(river_scene, environment_root, river_positions[i], large_scale);
    }

    place_scene(RIVER_CROSSING, environment_root, Vector3(0.0, 0.0, 92.0), large_scale);
    place_scene(DIRT_SCENE, environment_root, Vector3(-13.0, -0.05, 66.0), large_scale);
    place_scene(DESTROYED_SCENE, environment_root, Vector3(11.0, -0.05, 80.0), large_scale);
    place_scene(DESTROYED_SCENE, environment_root, Vector3(-18.0, -0.05, 116.0), large_scale, 90.0);

    PackedVector3Array tree_positions = {
        Vector3(-16, 0, 54), Vector3(-10, 0, 66), Vector3(14, 0, 60), Vector3(18, 0, 74),
        Vector3(-20, 0, 82), Vector3(20, 0, 88), Vector3(-14, 0, 108), Vector3(10, 0, 112),
        Vector3(18, 0, 122), Vector3(-18, 0, 128), Vector3(4, 0, 132), Vector3(-2, 0, 58)
    };

    for (int idx = 0; idx < tree_positions.size(); idx++) {
        Ref<PackedScene> tree_scene = FOREST_TREE_A;
        if (idx % 3 == 1) {
            tree_scene = FOREST_TREE_B;
        } else if (idx % 3 == 2) {
            tree_scene = FOREST_TREE_C;
        }
        place_scene(tree_scene, environment_root, tree_positions[idx], deco_scale);
        create_blocker(tree_positions[idx] + Vector3(0.0, 1.8, 0.0), Vector3(3.0, 3.6, 3.0));
    }

    double fence_positions[] = {-12.0, -8.0, 8.0, 12.0};
    for (double x : fence_positions) {
        place_scene(FENCE_SCENE, environment_root, Vector3(x, -0.08, 86.0), Vector3(8.0, 8.0, 8.0), 90.0);
    }

    create_blocker(Vector3(-30.0, 2.0, 95.0), Vector3(2.0, 4.0, 110.0));
    create_blocker(Vector3(30.0, 2.0, 95.0), Vector3(2.0, 4.0, 110.0));
    create_blocker(Vector3(0.0, 2.0, 42.0), Vector3(76.0, 4.0, 2.0));
    create_blocker(Vector3(0.0, 2.0, 146.0), Vector3(76.0, 4.0, 2.0));
}

void SoldierForestLevel::spawn_player() {
    if (SOLDIER_SCENE.is_null()) {
        return;
    }

    Node *inst = SOLDIER_SCENE->instantiate();
    player = Object::cast_to<CharacterBody3D>(inst);
    add_child(player);

    player->set_global_position(player_spawn->get_global_position());
    player->set_rotation_degrees(Vector3(0.0, 0.0, 0.0));

    player->connect("health_changed", Callable(this, "on_player_health_changed"));
    player->connect("weapon_changed", Callable(this, "on_weapon_changed"));
    player->connect("player_died", Callable(this, "on_player_died"));
    player->connect("ammo_changed", Callable(this, "on_player_ammo_changed"));
    player->connect("score_changed", Callable(this, "on_score_changed"));

    Variant hp = player->call("get_health");
    if (hp.get_type() == Variant::INT) {
        last_player_health = (int)hp;
    }
}

void SoldierForestLevel::spawn_enemies() {
    PackedVector3Array positions = {
        Vector3(12.0, 0.0, 64.0),
        Vector3(-12.0, 0.0, 78.0),
        Vector3(14.0, 0.0, 86.0),
        Vector3(-14.0, 0.0, 92.0)
    };

    for (int i = 0; i < positions.size(); i++) {
        Node *enemy = ENEMY_SCENE->instantiate();
        enemy_root->add_child(enemy);
        Node3D *enemy_3d = Object::cast_to<Node3D>(enemy);
        if (enemy_3d) {
            enemy_3d->set_global_position(positions[i]);
        }
        enemy->connect("died", Callable(this, "on_enemy_died"));
        remaining_enemies += 1;
    }
}

void SoldierForestLevel::spawn_pickups() {
    spawn_pickup("bridge_crate", Vector3(-15.0, 0.8, 62.0), 1);
    spawn_pickup("bridge_crate", Vector3(14.0, 0.8, 72.0), 1);
    spawn_pickup("bridge_crate", Vector3(-10.0, 0.8, 84.0), 1);
    spawn_pickup("ammo", Vector3(11.0, 0.8, 58.0), 18);
    spawn_pickup("ammo", Vector3(12.0, 0.8, 80.0), 24);
    spawn_pickup("health", Vector3(-12.0, 0.8, 76.0), 24);
    spawn_pickup("weapon", Vector3(2.5, 0.8, 68.0), 20, "Axe");
}

void SoldierForestLevel::spawn_pickup(const String &kind, const Vector3 &pos, int amount, const String &weapon_name) {
    Node *pickup = PICKUP_SCENE->instantiate();
    pickup_root->add_child(pickup);

    Node3D *pickup_3d = Object::cast_to<Node3D>(pickup);
    if (pickup_3d) {
        pickup_3d->set_position(pos);
    }

    pickup->set("kind", kind);
    pickup->set("amount", amount);
    pickup->set("weapon_name", weapon_name);
    pickup->connect("collected", Callable(this, "on_pickup_collected"));
}

void SoldierForestLevel::on_pickup_collected(const String &kind, int amount, const String &weapon_name) {
    if (kind == "bridge_crate") {
        crates_collected += amount;
        update_bridge_visuals();
        if (crates_collected >= crates_required && !bridge_ready) {
            complete_bridge();
        }
    } else if (kind == "weapon") {
        show_overlay("Weapon cache", "Heavy gear found: " + weapon_name + " unlocked with extra supplies.");
        Ref<SceneTreeTimer> timer = get_tree()->create_timer(1.0);
        timer->connect("timeout", Callable([this]() {
            if (!mission_complete && !mission_failed && overlay) {
                overlay->set_visible(false);
            }
        }));
    }

    update_hud();
}

void SoldierForestLevel::complete_bridge() {
    bridge_ready = true;

    bridge_blocker->set_process_mode(Node::PROCESS_MODE_DISABLED);
    bridge_blocker->set_collision_layer(0);
    bridge_blocker->set_collision_mask(0);

    show_overlay("Bridge objective complete", "The soldier finished the wooden bridge. Escort the convoy across the river.");
}

void SoldierForestLevel::on_enemy_died(int points) {
    remaining_enemies = MAX(remaining_enemies - 1, 0);
    update_hud();
}

void SoldierForestLevel::on_player_health_changed(int current, int maximum) {
    if (current < last_player_health) {
        convoy_integrity = MAX(convoy_integrity - 1, 0);
    }
    last_player_health = current;

    status_label->set_text(
        "Health: " + String::num_int64(current) +
        " / " + String::num_int64(maximum) +
        " | Convoy: " + String::num_int64(convoy_integrity) +
        " / 10 | Enemies: " + String::num_int64(remaining_enemies)
    );
}

void SoldierForestLevel::on_weapon_changed(const String &weapon_name, int damage, double range_value) {
    weapon_label->set_text(
        "Weapon: " + weapon_name +
        " | Damage: " + String::num_int64(damage) +
        " | Range: " + String::num_real(range_value)
    );
}

void SoldierForestLevel::on_player_ammo_changed(int current, int reserve) {
    score_label->set_text(
        "Ammo: " + String::num_int64(current) + " | " + String::num_int64(reserve)
    );
}

void SoldierForestLevel::on_score_changed(int value) {
    if (!player || !Object::is_instance_valid(player)) {
        return;
    }

    Variant ammo_text = player->call("get_ammo_text");
    score_label->set_text(
        "Score: " + String::num_int64(value) + " | Ammo: " + String(ammo_text)
    );
}

void SoldierForestLevel::on_player_died() {
    mission_failed = true;

    // TODO: map to your C++ GameState singleton.
    show_overlay("Mission failed", "The convoy was lost in the forest. Press R to restart.");
    Input::get_singleton()->set_mouse_mode(Input::MOUSE_MODE_VISIBLE);
}

void SoldierForestLevel::on_exit_body_entered(Node3D *body) {
    if (body != player || mission_failed || !bridge_ready) {
        return;
    }

    mission_complete = true;

    int score = 0;
    Variant score_var = player->call("get_score");
    if (score_var.get_type() == Variant::INT) {
        score = (int)score_var;
    }

    show_overlay(
        "Part 2 complete",
        "Convoy survived the ruined forest. Resources delivered to the engineer: " +
        String::num_int64(convoy_integrity) + " / 10. Score: " + String::num_int64(score) + "."
    );

    Input::get_singleton()->set_mouse_mode(Input::MOUSE_MODE_VISIBLE);

    Ref<SceneTreeTimer> timer = get_tree()->create_timer(2.2);
    timer->connect("timeout", Callable([this]() {
        get_tree()->change_scene_to_file("res://scenes/engineer_scene.tscn");
    }));
}

void SoldierForestLevel::update_hud() {
    if (player && Object::is_instance_valid(player)) {
        int health = (int)player->call("get_health");
        int max_health = (int)player->get("max_health");
        int score = (int)player->call("get_score");
        String ammo_text = String(player->call("get_ammo_text"));
        String weapon_name = String(player->call("get_weapon_name"));

        status_label->set_text(
            "Health: " + String::num_int64(health) +
            " / " + String::num_int64(max_health) +
            " | Convoy: " + String::num_int64(convoy_integrity) +
            " / 10 | Enemies: " + String::num_int64(remaining_enemies)
        );
        weapon_label->set_text("Weapon: " + weapon_name);
        score_label->set_text(
            "Score: " + String::num_int64(score) + " | Ammo: " + ammo_text
        );
    } else {
        status_label->set_text(
            "Health: -- | Convoy: " + String::num_int64(convoy_integrity) +
            " / 10 | Enemies: " + String::num_int64(remaining_enemies)
        );
        weapon_label->set_text("Weapon: --");
        score_label->set_text("Score: --");
    }

    help_label->set_text("LMB attack | RMB aim | Shift run faster | Search crates for bridge, ammo and weapon supplies.");
}

void SoldierForestLevel::show_overlay(const String &title, const String &subtitle) {
    overlay->set_visible(true);
    overlay_title->set_text(title);
    overlay_subtitle->set_text(subtitle);
}

void SoldierForestLevel::draw_minimap_overlay() {
    if (!player || !Object::is_instance_valid(player) || !minimap_overlay) {
        return;
    }

    Rect2 rect = minimap_overlay->get_rect();
    Vector2 center = rect.size * 0.5;
    double pixels_per_unit = 2.0;
    double half_range = MIN(rect.size.x, rect.size.y) * 0.5 - 14.0;
    Vector3 player_pos = player->get_global_position();

    minimap_overlay->draw_circle(center, 5.0, Color(0.25, 0.95, 1.0, 1.0));

    Vector2 facing(-Math::sin(player->get_rotation().y), -Math::cos(player->get_rotation().y));
    Vector2 arrow_tip = center + facing * 12.0;
    Vector2 perp(-facing.y, facing.x);

    PackedVector2Array tri;
    tri.push_back(arrow_tip);
    tri.push_back(center - facing * 4.0 + perp * 4.5);
    tri.push_back(center - facing * 4.0 - perp * 4.5);
    minimap_overlay->draw_colored_polygon(tri, Color(0.9, 1.0, 1.0, 0.95));

    Array enemies = get_tree()->get_nodes_in_group("soldier_enemy");
    for (int i = 0; i < enemies.size(); i++) {
        Node3D *enemy = Object::cast_to<Node3D>(enemies[i]);
        if (!enemy || !Object::is_instance_valid(enemy)) {
            continue;
        }
        Vector2 pos = world_to_minimap(enemy->get_global_position(), player_pos, center, pixels_per_unit, half_range);
        minimap_overlay->draw_circle(pos, 4.0, Color(1.0, 0.2, 0.16, 0.95));
    }

    Array pickups = pickup_root->get_children();
    for (int i = 0; i < pickups.size(); i++) {
        Node *pickup = Object::cast_to<Node>(pickups[i]);
        Node3D *pickup_node = Object::cast_to<Node3D>(pickup);
        if (!pickup_node || !Object::is_instance_valid(pickup_node)) {
            continue;
        }

        Vector2 marker_pos = world_to_minimap(pickup_node->get_global_position(), player_pos, center, pixels_per_unit, half_range);
        String kind = String(pickup->get("kind"));
        Color col(1.0, 0.78, 0.2, 0.95);

        if (kind == "bridge_crate") col = Color(0.72, 0.46, 0.2, 0.95);
        else if (kind == "weapon") col = Color(0.24, 0.65, 1.0, 0.95);
        else if (kind == "health") col = Color(0.22, 0.95, 0.4, 0.95);

        minimap_overlay->draw_rect(Rect2(marker_pos - Vector2(3.5, 3.5), Vector2(7, 7)), col, true);
    }

    Vector2 exit_pos = world_to_minimap(exit_zone->get_global_position(), player_pos, center, pixels_per_unit, half_range);
    minimap_overlay->draw_circle(exit_pos, 5.0, Color(0.95, 0.94, 0.35, 0.95));

    if (magic_portal && Object::is_instance_valid(magic_portal)) {
        Vector2 portal_pos = world_to_minimap(magic_portal->get_global_position(), player_pos, center, pixels_per_unit, half_range);
        double d = 7.0;

        PackedVector2Array diamond;
        diamond.push_back(portal_pos + Vector2(0, -d));
        diamond.push_back(portal_pos + Vector2(d, 0));
        diamond.push_back(portal_pos + Vector2(0, d));
        diamond.push_back(portal_pos + Vector2(-d, 0));
        minimap_overlay->draw_colored_polygon(diamond, Color(0.1, 1.0, 0.45, 1.0));

        Ref<Font> font = ThemeDB::get_singleton()->get_fallback_font();
        minimap_overlay->draw_string(font, portal_pos + Vector2(-12, -10), "P3", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.1, 1.0, 0.45, 1.0));
    }

    if (!bridge_ready) {
        Vector2 bridge_pos = world_to_minimap(bridge_blocker->get_global_position(), player_pos, center, pixels_per_unit, half_range);
        minimap_overlay->draw_circle(bridge_pos, 5.0, Color(1.0, 0.58, 0.15, 0.95));
    }
}

Vector2 SoldierForestLevel::world_to_minimap(const Vector3 &world_pos, const Vector3 &player_pos, const Vector2 &center, double scale_units, double clamp_radius) {
    Vector2 delta((world_pos.x - player_pos.x) * scale_units, (world_pos.z - player_pos.z) * scale_units);
    if (delta.length() > clamp_radius) {
        delta = delta.normalized() * clamp_radius;
    }
    return center + delta;
}

void SoldierForestLevel::place_scene(const Ref<PackedScene> &scene, Node3D *parent, const Vector3 &position, const Vector3 &scale, double rotation_y_degrees) {
    if (scene.is_null() || !parent) {
        return;
    }

    Node *inst = scene->instantiate();
    Node3D *instance = Object::cast_to<Node3D>(inst);
    if (!instance) {
        memdelete(inst);
        return;
    }

    parent->add_child(instance);
    instance->set_position(position);
    instance->set_scale(scale);
    Vector3 rot_deg = instance->get_rotation_degrees();
    rot_deg.y = rotation_y_degrees;
    instance->set_rotation_degrees(rot_deg);
}

void SoldierForestLevel::create_blocker(const Vector3 &position, const Vector3 &size) {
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

void SoldierForestLevel::create_ground_plane() {
    Ref<StandardMaterial3D> mat;
    mat.instantiate();
    mat->set_albedo(Color(0.16, 0.22, 0.17, 1.0));
    mat->set_roughness(0.96);

    MeshInstance3D *mesh_instance = memnew(MeshInstance3D);
    Ref<PlaneMesh> mesh;
    mesh.instantiate();
    mesh->set_size(Vector2(120.0, 120.0));
    mesh_instance->set_mesh(mesh);
    mesh_instance->set_material_override(mat);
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

void SoldierForestLevel::create_river_zone() {
    Ref<StandardMaterial3D> abyss_mat;
    abyss_mat.instantiate();
    abyss_mat->set_albedo(Color(0.02, 0.05, 0.08, 1.0));
    abyss_mat->set_emission_enabled(true);
    abyss_mat->set_emission(Color(0.01, 0.03, 0.05, 1.0));
    abyss_mat->set_emission_energy_multiplier(0.35);
    abyss_mat->set_roughness(1.0);

    MeshInstance3D *abyss = memnew(MeshInstance3D);
    Ref<BoxMesh> abyss_mesh;
    abyss_mesh.instantiate();
    abyss_mesh->set_size(Vector3(34.0, 10.0, 22.0));
    abyss->set_mesh(abyss_mesh);
    abyss->set_material_override(abyss_mat);
    abyss->set_position(Vector3(0.0, -4.6, 96.0));
    add_child(abyss);

    Ref<StandardMaterial3D> mist_mat;
    mist_mat.instantiate();
    mist_mat->set_albedo(Color(0.05, 0.09, 0.1, 0.42));
    mist_mat->set_emission_enabled(true);
    mist_mat->set_emission(Color(0.02, 0.05, 0.06, 1.0));
    mist_mat->set_emission_energy_multiplier(0.45);
    mist_mat->set_shading_mode(BaseMaterial3D::SHADING_MODE_UNSHADED);
    mist_mat->set_transparency(BaseMaterial3D::TRANSPARENCY_ALPHA);

    double ys[] = {-2.6, -4.2};
    for (double y : ys) {
        MeshInstance3D *mist = memnew(MeshInstance3D);
        Ref<PlaneMesh> mist_mesh;
        mist_mesh.instantiate();
        mist_mesh->set_size(Vector2(28.0, 18.0));
        mist->set_mesh(mist_mesh);
        mist->set_material_override(mist_mat);
        mist->set_position(Vector3(0.0, y, 96.0));
        mist->set_rotation_degrees(Vector3(-90.0, 0.0, 0.0));
        add_child(mist);
    }

    Ref<StandardMaterial3D> water_mat;
    water_mat.instantiate();
    water_mat->set_albedo(Color(0.08, 0.28, 0.36, 0.92));
    water_mat->set_emission_enabled(true);
    water_mat->set_emission(Color(0.04, 0.18, 0.24, 1.0));
    water_mat->set_emission_energy_multiplier(0.55);
    water_mat->set_roughness(0.08);
    water_mat->set_metallic(0.05);
    water_mat->set_transparency(BaseMaterial3D::TRANSPARENCY_ALPHA);

    MeshInstance3D *water = memnew(MeshInstance3D);
    Ref<PlaneMesh> water_mesh;
    water_mesh.instantiate();
    water_mesh->set_size(Vector2(42.0, 28.0));
    water->set_mesh(water_mesh);
    water->set_material_override(water_mat);
    water->set_position(Vector3(0.0, 0.22, 96.0));
    add_child(water);

    Ref<StandardMaterial3D> wall_mat;
    wall_mat.instantiate();
    wall_mat->set_albedo(Color(0.24, 0.2, 0.16, 1.0));
    wall_mat->set_roughness(0.98);

    double sides[] = {-17.2, 17.2};
    for (double side_x : sides) {
        MeshInstance3D *wall = memnew(MeshInstance3D);
        Ref<BoxMesh> wall_mesh;
        wall_mesh.instantiate();
        wall_mesh->set_size(Vector3(1.2, 8.0, 24.0));
        wall->set_mesh(wall_mesh);
        wall->set_material_override(wall_mat);
        wall->set_position(Vector3(side_x, -2.5, 96.0));
        add_child(wall);
    }

    Ref<StandardMaterial3D> cliff_mat;
    cliff_mat.instantiate();
    cliff_mat->set_albedo(Color(0.17, 0.14, 0.12, 1.0));
    cliff_mat->set_roughness(1.0);

    double zs[] = {90.0, 102.0};
    for (double z : zs) {
        MeshInstance3D *cliff = memnew(MeshInstance3D);
        Ref<BoxMesh> cliff_mesh;
        cliff_mesh.instantiate();
        cliff_mesh->set_size(Vector3(34.0, 8.0, 1.8));
        cliff->set_mesh(cliff_mesh);
        cliff->set_material_override(cliff_mat);
        cliff->set_position(Vector3(0.0, -2.7, z));
        add_child(cliff);
    }

    Ref<StandardMaterial3D> bank_mat;
    bank_mat.instantiate();
    bank_mat->set_albedo(Color(0.34, 0.27, 0.18, 1.0));
    bank_mat->set_roughness(0.98);

    MeshInstance3D *north_bank = memnew(MeshInstance3D);
    Ref<BoxMesh> north_bank_mesh;
    north_bank_mesh.instantiate();
    north_bank_mesh->set_size(Vector3(44.0, 1.0, 6.0));
    north_bank->set_mesh(north_bank_mesh);
    north_bank->set_material_override(bank_mat);
    north_bank->set_position(Vector3(0.0, 0.48, 84.5));
    add_child(north_bank);

    MeshInstance3D *south_bank = memnew(MeshInstance3D);
    Ref<BoxMesh> south_bank_mesh;
    south_bank_mesh.instantiate();
    south_bank_mesh->set_size(Vector3(44.0, 1.0, 6.0));
    south_bank->set_mesh(south_bank_mesh);
    south_bank->set_material_override(bank_mat);
    south_bank->set_position(Vector3(0.0, 0.48, 107.5));
    add_child(south_bank);

    Ref<StandardMaterial3D> lip_mat;
    lip_mat.instantiate();
    lip_mat->set_albedo(Color(0.46, 0.38, 0.28, 1.0));
    lip_mat->set_roughness(0.96);

    double lip_zs[] = {88.9, 103.1};
    for (double z : lip_zs) {
        MeshInstance3D *lip = memnew(MeshInstance3D);
        Ref<BoxMesh> lip_mesh;
        lip_mesh.instantiate();
        lip_mesh->set_size(Vector3(34.0, 1.2, 1.5));
        lip->set_mesh(lip_mesh);
        lip->set_material_override(lip_mat);
        lip->set_position(Vector3(0.0, -0.2, z));
        add_child(lip);
    }

    Ref<StandardMaterial3D> ruin_mat;
    ruin_mat.instantiate();
    ruin_mat->set_albedo(Color(0.38, 0.24, 0.11, 1.0));
    ruin_mat->set_roughness(0.94);

    MeshInstance3D *broken_left = memnew(MeshInstance3D);
    Ref<BoxMesh> broken_left_mesh;
    broken_left_mesh.instantiate();
    broken_left_mesh->set_size(Vector3(8.0, 0.55, 3.5));
    broken_left->set_mesh(broken_left_mesh);
    broken_left->set_material_override(ruin_mat);
    broken_left->set_position(Vector3(-10.5, 1.0, 95.2));
    broken_left->set_rotation_degrees(Vector3(0.0, 12.0, -18.0));
    add_child(broken_left);

    MeshInstance3D *broken_right = memnew(MeshInstance3D);
    Ref<BoxMesh> broken_right_mesh;
    broken_right_mesh.instantiate();
    broken_right_mesh->set_size(Vector3(8.0, 0.55, 3.5));
    broken_right->set_mesh(broken_right_mesh);
    broken_right->set_material_override(ruin_mat);
    broken_right->set_position(Vector3(10.8, 0.92, 96.8));
    broken_right->set_rotation_degrees(Vector3(0.0, -15.0, 16.0));
    add_child(broken_right);

    Vector3 support_positions[] = {
        Vector3(-13.4, -0.8, 95.4),
        Vector3(13.6, -0.9, 96.6)
    };

    for (const Vector3 &support_pos : support_positions) {
        MeshInstance3D *support = memnew(MeshInstance3D);
        Ref<BoxMesh> support_mesh;
        support_mesh.instantiate();
        support_mesh->set_size(Vector3(0.65, 3.2, 0.65));
        support->set_mesh(support_mesh);
        support->set_material_override(ruin_mat);
        support->set_position(support_pos);
        support->set_rotation_degrees(Vector3(0.0, 0.0, support_pos.x < 0.0 ? 18.0 : -18.0));
        add_child(support);
    }

    Ref<StandardMaterial3D> foam_mat;
    foam_mat.instantiate();
    foam_mat->set_albedo(Color(0.82, 0.94, 0.96, 0.68));
    foam_mat->set_emission_enabled(true);
    foam_mat->set_emission(Color(0.68, 0.88, 0.92, 1.0));
    foam_mat->set_emission_energy_multiplier(0.7);
    foam_mat->set_shading_mode(BaseMaterial3D::SHADING_MODE_UNSHADED);
    foam_mat->set_transparency(BaseMaterial3D::TRANSPARENCY_ALPHA);

    double foam_zs[] = {89.8, 102.2};
    for (double z : foam_zs) {
        MeshInstance3D *foam = memnew(MeshInstance3D);
        Ref<PlaneMesh> foam_mesh;
        foam_mesh.instantiate();
        foam_mesh->set_size(Vector2(36.0, 2.0));
        foam->set_mesh(foam_mesh);
        foam->set_material_override(foam_mat);
        foam->set_position(Vector3(0.0, 0.26, z));
        add_child(foam);
    }
}

void SoldierForestLevel::create_bridge_progress_visuals() {
    bridge_segments.clear();

    Ref<StandardMaterial3D> wood_material;
    wood_material.instantiate();
    wood_material->set_albedo(Color(0.54, 0.34, 0.16, 1.0));
    wood_material->set_roughness(0.94);

    Vector3 segment_positions[] = {
        Vector3(0.0, 1.08, -4.0),
        Vector3(0.0, 1.08, 0.0),
        Vector3(0.0, 1.08, 4.0)
    };

    for (const Vector3 &pos : segment_positions) {
        MeshInstance3D *mesh_instance = memnew(MeshInstance3D);
        Ref<BoxMesh> mesh;
        mesh.instantiate();
        mesh->set_size(Vector3(8.0, 0.5, 3.4));
        mesh_instance->set_mesh(mesh);
        mesh_instance->set_material_override(wood_material);
        mesh_instance->set_position(pos);
        mesh_instance->set_visible(false);
        bridge_visual->add_child(mesh_instance);
        bridge_segments.append(mesh_instance);

        MeshInstance3D *log_left = memnew(MeshInstance3D);
        Ref<BoxMesh> log_mesh_left;
        log_mesh_left.instantiate();
        log_mesh_left->set_size(Vector3(0.6, 1.6, 3.5));
        log_left->set_mesh(log_mesh_left);
        log_left->set_material_override(wood_material);
        log_left->set_position(pos + Vector3(-3.0, -0.82, 0.0));
        log_left->set_visible(false);
        bridge_visual->add_child(log_left);
        bridge_segments.append(log_left);

        MeshInstance3D *log_right = memnew(MeshInstance3D);
        Ref<BoxMesh> log_mesh_right;
        log_mesh_right.instantiate();
        log_mesh_right->set_size(Vector3(0.6, 1.6, 3.5));
        log_right->set_mesh(log_mesh_right);
        log_right->set_material_override(wood_material);
        log_right->set_position(pos + Vector3(3.0, -0.82, 0.0));
        log_right->set_visible(false);
        bridge_visual->add_child(log_right);
        bridge_segments.append(log_right);
    }
}

void SoldierForestLevel::update_bridge_visuals() {
    int completed_sections = MIN(crates_collected, crates_required);
    for (int idx = 0; idx < bridge_segments.size(); idx++) {
        MeshInstance3D *seg = Object::cast_to<MeshInstance3D>(bridge_segments[idx]);
        if (!seg) continue;
        int section_index = idx / 3;
        seg->set_visible(section_index < completed_sections);
    }
}

void SoldierForestLevel::on_portal_body_entered(Node3D *body) {
    if (body != player) {
        return;
    }
    get_tree()->change_scene_to_file("res://scenes/engineer_scene.tscn");
}