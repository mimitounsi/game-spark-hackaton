# 💉 L'Ultime Dose

> *"Helping everyone is impossible. Every life matters. There is no perfect choice."*

**L'Ultime Dose** is a serious narrative game developed for the **SPARK C++ Competition** — Theme: *War & Human Charity*.  
Built with **Godot 4.6** and a custom **C++ GDExtension**, it places the player at the center of impossible moral decisions during a wartime medical crisis.

---

## 🎮 Gameplay Overview

The game unfolds across **one single level** told through **three perspectives**, each connected by the consequences of your choices:

| Phase | Character | Role |
|-------|-----------|------|
| 🩺 Phase 1 | **Leila** — The Doctor | Triage and medical resource distribution |
| 🪖 Phase 2 | **Idriss** — The Soldier | Escort the supply convoy under enemy pressure |
| ⚙️ Phase 3 | **Nassim** — The Engineer | Repair and activate the final cure machine |

Every decision you make ripples forward. Resources are shared across all three phases — what Leila wastes, Nassim cannot use.

---

## ⚖️ Moral Dilemmas

The game features **5+ implemented dilemmas**, each with visible consequences:

1. 🧬 Save a scientist **or** save multiple civilians
2. 💊 Treat an enemy combatant **or** refuse
3. 🚛 Defend the convoy **or** retreat to preserve soldiers
4. 🌉 Build a stable bridge (takes time) **or** cross immediately (dangerous)
5. ⚡ Push the machine to full capacity **or** play it safe

> There is no good ending hidden behind a right answer — only *your* answer.

---

## 📊 Resource System

Six resources evolve throughout the game based on your choices:

| Resource | Description |
|----------|-------------|
| 💊 Medicaments | Used by Leila, needed by Nassim |
| 🍞 Food | Sustains morale and movement |
| 💪 Moral | Affects soldier effectiveness |
| 🚚 Convoy | Critical for delivery success |
| 🪖 Soldiers | Lost in battle, cannot be recovered |
| ⏱️ Engineer Time | Limited window to produce the cure |
| 🔴 Enemy Pressure | Rises with retreats and delays |
| 🧪 Cure Potential | The final metric that determines your ending |

---

## 🏁 Two Endings

- ✅ **Positive Ending** — The cure is produced in time. Humanity has a chance.
- ❌ **Negative Ending** — The cure is lost. Every choice led here.

---

## 🛠️ Tech Stack

| Component | Technology |
|-----------|------------|
| Game Engine | **Godot 4.6** (Forward Plus renderer) |
| Core Logic | **C++** via GDExtension |
| Physics | Jolt Physics (3D) |
| Rendering | DirectX 12 (Windows), MSAA 4× |
| State Management | GDScript `GameState` autoload singleton |

---

## 📁 Project Structure

```
last/
├── scenes/
│   └── doctor_scene.tscn       # Main entry point (Doctor phase)
├── cpp/
│   ├── src/
│   │   └── spark_competition_screen.cpp   # Core game logic in C++
│   ├── include/                # C++ headers
│   ├── classes/                # GDExtension class bindings
│   └── lultime_dose.gdextension
├── scripts/
│   └── game_state.gd           # Global state autoload
├── assets/                     # Sprites, models, sounds
├── sounds/
├── fonts/
├── splash-screen.png
└── project.godot
```

---

## 🚀 Getting Started

### Prerequisites

- [Godot 4.6](https://godotengine.org/) (with Forward Plus renderer)
- A C++ compiler (GCC / MSVC) — only needed if rebuilding the extension

### Run the game

1. Clone or download this repository
2. Open **Godot 4.6**
3. Click **Import** and select the `project.godot` file
4. Press **F5** or click ▶ to run

> The compiled GDExtension binary is already included in `cpp/bin/`.  
> No need to recompile C++ unless you modify the source.

### Rebuild the C++ extension (optional)

```bash
cd cpp
scons
```

---

## 🎯 Competition Compliance

This project was built for **Thème 1 — Guerre & Charité Humaine** of the SPARK C++ competition.

| Requirement | Status |
|-------------|--------|
| Single playable level | ✅ |
| Core logic in C++ via GDExtension | ✅ |
| 3+ moral dilemmas | ✅ (5 implemented) |
| Resource management system | ✅ |
| Visible consequences per choice | ✅ |
| 3-act progression (Doctor / Soldier / Engineer) | ✅ |
| Two distinct endings | ✅ |

---

## 👩‍💻 Author

**Mariem Tounsi** — ESPRIT Engineering Student, 2nd Year  
Game design, C++ integration & Godot development

---

## 📜 License

Game assets (sprites, models, sounds) are [**CC0 licensed**](https://creativecommons.org/publicdomain/zero/1.0/) — free to use without attribution.  
Original game code is © 2026 — All rights reserved.
