# L'Ultime Dose - Alignement Competition

Prototype concu pour `Thematique 1 : Guerre & Charite Humaine`.

Objectifs du cahier des charges couverts :

- un seul niveau jouable
- logique principale en C++ via GDExtension Godot
- plus de 3 dilemmes moraux
- gestion de ressources
- consequences visibles apres chaque choix
- progression en 3 parties : Docteur, Soldat, Ingenieur
- deux fins

Fichiers principaux :

- Scene : `res://scenes/lultime_dose.tscn`
- Extension : `res://cpp/lultime_dose.gdextension`
- Logique C++ : `res://cpp/src/spark_competition_screen.cpp`

Boucle de jeu :

1. Le Docteur choisit comment distribuer les ressources medicales.
2. Le Soldat escorte le convoi et gere les pertes.
3. L'Ingenieur tente de produire la cure finale.
4. Les ressources, le temps et la pression ennemie determinent la fin.

Roles nommes :

- Leila : medecin
- Idriss : soldat
- Nassim : ingenieur

Messages transmis :

- aider tout le monde est impossible
- chaque vie compte
- il n'existe pas de choix parfait
- la survie et la justice entrent parfois en conflit
