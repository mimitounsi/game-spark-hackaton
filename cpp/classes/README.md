# Classes

This folder is the quick map of the main gameplay classes.

## Proposed classes

### DoctorLevel
- Role: controls Level 1 flow
- Scene responsibility: doctor mission, villagers, gate unlock, transition to soldier level
- Suggested files:
  - `cpp/include/game/scenes/doctor_level.h`
  - `cpp/src/scenes/doctor_level.cpp`

### DoctorPlayer
- Role: player controller for the doctor
- Scene responsibility: movement, interaction, healing action
- Suggested files:
  - `cpp/include/game/characters/doctor_player.h`
  - `cpp/src/characters/doctor_player.cpp`

### SoldierLevel
- Role: controls Level 2 flow
- Scene responsibility: convoy, enemies, bridge objective, transition to quiz
- Suggested files:
  - `cpp/include/game/scenes/soldier_level.h`
  - `cpp/src/scenes/soldier_level.cpp`

### SoldierPlayer
- Role: player controller for the soldier
- Scene responsibility: movement, shooting, ammo, score
- Suggested files:
  - `cpp/include/game/characters/soldier_player.h`
  - `cpp/src/characters/soldier_player.cpp`

### EngineerLevel
- Role: controls Level 3 flow
- Scene responsibility: lab tasks, robot enemy, wire puzzle, final machine
- Suggested files:
  - `cpp/include/game/scenes/engineer_level.h`
  - `cpp/src/scenes/engineer_level.cpp`

### EngineerPlayer
- Role: player controller for the engineer
- Scene responsibility: movement, task interaction, lab navigation
- Suggested files:
  - `cpp/include/game/characters/engineer_player.h`
  - `cpp/src/characters/engineer_player.cpp`

### Enemy
- Role: shared base enemy logic
- Scene responsibility: chase player, attack, health, death
- Suggested files:
  - `cpp/include/game/characters/enemy.h`
  - `cpp/src/characters/enemy.cpp`

### Pickup
- Role: shared pickup logic
- Scene responsibility: ammo, health, bridge crates, doctor supplies, key items
- Suggested files:
  - `cpp/include/game/objects/pickup.h`
  - `cpp/src/objects/pickup.cpp`

### GameState
- Role: shared global state singleton
- Scene responsibility: values passed from doctor to soldier to engineer
- Suggested files:
  - `cpp/include/game/core/game_state.h`
  - `cpp/src/core/game_state.cpp`

## Simple grouping

- Levels:
  - `DoctorLevel`
  - `SoldierLevel`
  - `EngineerLevel`

- Players:
  - `DoctorPlayer`
  - `SoldierPlayer`
  - `EngineerPlayer`

- Shared systems:
  - `Enemy`
  - `Pickup`
  - `GameState`
