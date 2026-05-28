# C++ Project Structure

This project has two different C++ areas:

- `cpp/godot-cpp/`
  The external Godot C++ bindings library.
  Do not put your gameplay classes here.

- `cpp/include/` and `cpp/src/`
  Your game code.

Recommended layout:

```text
cpp/
  include/
    game/
      characters/
      scenes/
      ui/
  src/
    characters/
    scenes/
    ui/
    register_types.cpp
    register_types.h
  godot-cpp/
```

Current game classes:

- `game::SparkCompetitionScreen`
- `game::CppPlayerController`
- `game::CppDoctorLevel`

Rules:

- Put player, enemy, NPC, and weapon classes in `characters/`
- Put level controllers and game modes in `scenes/`
- Put menus and HUD controllers in `ui/`
- Only register classes in `register_types.cpp`
- Leave `godot-cpp/core`, `godot-cpp/variant`, and `godot-cpp/src` alone
