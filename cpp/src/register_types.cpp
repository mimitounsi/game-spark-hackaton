#include "register_types.h"

#include <gdextension_interface.h>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

#include "game/characters/cpp_player_controller.h"
#include "game/characters/doctor_player.h"
#include "game/characters/enemy.h"
#include "game/characters/engineer_player.h"
#include "game/characters/soldier_player.h"
#include "game/scenes/cpp_doctor_level.h"
#include "game/scenes/doctor_level.h"
#include "game/scenes/engineer_level.h"
#include "game/scenes/soldier_level.h"
#include "game/objects/pickup.h"
#include "game/ui/spark_competition_screen.h"

using namespace godot;

void initialize_lultime_dose_module(ModuleInitializationLevel p_level) {
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }

    GDREGISTER_CLASS(game::SparkCompetitionScreen);
    GDREGISTER_CLASS(game::CppPlayerController);
    GDREGISTER_CLASS(game::CppDoctorLevel);
    GDREGISTER_CLASS(game::DoctorLevel);
    GDREGISTER_CLASS(game::DoctorPlayer);
    GDREGISTER_CLASS(game::SoldierLevel);
    GDREGISTER_CLASS(game::SoldierPlayer);
    GDREGISTER_CLASS(game::EngineerLevel);
    GDREGISTER_CLASS(game::EngineerPlayer);
    GDREGISTER_CLASS(game::Enemy);
    GDREGISTER_CLASS(game::Pickup);
}

void uninitialize_lultime_dose_module(ModuleInitializationLevel p_level) {
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }
}

extern "C" {
GDExtensionBool GDE_EXPORT lultime_dose_library_init(
        GDExtensionInterfaceGetProcAddress p_get_proc_address,
        GDExtensionClassLibraryPtr p_library,
        GDExtensionInitialization *r_initialization) {
    godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);

    init_obj.register_initializer(initialize_lultime_dose_module);
    init_obj.register_terminator(uninitialize_lultime_dose_module);
    init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);

    return init_obj.init();
}
}
