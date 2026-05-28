#include "game/ui/spark_competition_screen.h"

#include <godot_cpp/classes/button.hpp>
#include <godot_cpp/classes/control.hpp>
#include <godot_cpp/classes/label.hpp>
#include <godot_cpp/classes/rich_text_label.hpp>
#include <godot_cpp/classes/scene_tree.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/callable.hpp>

using namespace godot;

namespace game {

void SparkCompetitionScreen::_bind_methods() {
	ClassDB::bind_method(D_METHOD("_on_choice_a_pressed"), &SparkCompetitionScreen::_on_choice_a_pressed);
	ClassDB::bind_method(D_METHOD("_on_choice_b_pressed"), &SparkCompetitionScreen::_on_choice_b_pressed);
}

void SparkCompetitionScreen::_ready() {
	title_label = get_node<Label>("Margin/Content/Header/Title");
	phase_label = get_node<Label>("Margin/Content/Header/Phase");
	prompt_label = get_node<RichTextLabel>("Margin/Content/PromptPanel/Prompt");
	feedback_label = get_node<RichTextLabel>("Margin/Content/Body/Main/FeedbackPanel/Feedback");
	stats_label = get_node<RichTextLabel>("Margin/Content/Body/Sidebar/StatsPanel/StatsScroll/Stats");
	choice_a_button = get_node<Button>("Margin/Content/Body/Main/Choices/ChoiceA");
	choice_b_button = get_node<Button>("Margin/Content/Body/Main/Choices/ChoiceB");

	if (choice_a_button != nullptr) {
		choice_a_button->connect("pressed", Callable(this, "_on_choice_a_pressed"));
	}
	if (choice_b_button != nullptr) {
		choice_b_button->connect("pressed", Callable(this, "_on_choice_b_pressed"));
	}

	reset_game_state();
	refresh_ui();
}

void SparkCompetitionScreen::reset_game_state() {
	current_step = 0;
	finished = false;
	happy_ending = false;

	food = 6;
	medicine = 5;
	morale = 5;
	convoy = 5;
	soldiers = 4;
	engineer_time = 4;
	enemy_pressure = 2;
	cure_potential = 0;

	scientist_saved = false;
	civilians_supported = false;
	enemy_treated = false;
	intel_gained = false;
	bridge_secured = false;

	feedback_text = "Le briefing est pret. Chaque decision change les ressources qui atteindront l'ingenieur.";
}

String SparkCompetitionScreen::get_phase_name() const {
	if (finished) {
		return "Fin de mission";
	}

	if (current_step <= 1) {
		return "Partie 1 : Le Docteur";
	}
	if (current_step <= 3) {
		return "Partie 2 : Le Soldat";
	}
	return "Partie 3 : L'Ingenieur";
}

String SparkCompetitionScreen::get_title_text() const {
	if (finished) {
		return happy_ending ? "Fin 1 : Cure Delivered" : "Fin 2 : Too Late";
	}

	switch (current_step) {
		case 0:
			return "Dilemme 1 : Groupe ou individu";
		case 1:
			return "Dilemme 2 : Soigner l'ennemi";
		case 2:
			return "Dilemme 3 : Attaque sur le convoi";
		case 3:
			return "Dilemme 4 : Le pont improvise";
		default:
			return "Dilemme final : Sacrifice ou securite";
	}
}

String SparkCompetitionScreen::get_prompt_text() const {
	if (finished) {
		String ending_summary;
		if (happy_ending) {
			ending_summary =
					"[b]La machine est reparee avant la fin du temps imparti.[/b]\n\n"
					"Le scientifique sauve a ameliore la calibration, le convoi a livre assez de materiel et "
					"l'equipe a resiste a la pression ennemie.\n\n"
					"[i]Message : Meme dans la guerre, l'humanite peut gagner.[/i]";
		} else {
			ending_summary =
					"[b]La production echoue.[/b]\n\n"
					"Le temps, les pertes du convoi ou la pression ennemie ont depasse la capacite de l'equipe. "
					"La cure n'est pas livree.\n\n"
					"[i]Message : survivre sans unite mene a l'echec.[/i]";
		}
		return ending_summary + "\n\nClique sur [b]Rejouer[/b] pour tester une autre strategie.";
	}

	switch (current_step) {
		case 0:
			return "Leila, la medecin du refuge, doit faire un triage impossible. Tu n'as pas assez de medicaments pour tout le monde.\n\n"
				   "Un [b]scientifique[/b] gravement blesse pourrait accelerer la cure finale. "
				   "En meme temps, [b]cinq civils[/b] vont mourir sans aide immediate.";
		case 1:
			return "Un combattant ennemi est capture, grievement blesse. Le soigner pourrait reveler un itineraire "
				   "plus sur pour le convoi, mais il pourrait aussi trahir le groupe plus tard.";
		case 2:
			return "Idriss escorte le convoi medical sous le feu ennemi. Il doit choisir entre tenir la position pour "
				   "proteger les caisses ou decrocher pour preserver les vies restantes.";
		case 3:
			return "Le pont principal est detruit. Pour avancer, le soldat peut recuperer des caisses et batir un "
				   "passage stable, ou tenter une traversee rapide au risque de perdre du materiel.";
		default:
			return "Nassim, l'ingenieur, arrive devant une machine instable. Les ressources du medecin et du soldat "
				   "determinent sa marge d'action. Une surcharge peut produire plus de cure, mais l'explosion reste possible.";
	}
}

String SparkCompetitionScreen::get_choice_a_text() const {
	if (finished) {
		return "Rejouer";
	}

	switch (current_step) {
		case 0:
			return "Sauver le scientifique";
		case 1:
			return "Soigner l'ennemi";
		case 2:
			return "Defendre le convoi";
		case 3:
			return "Construire un pont stable";
		default:
			return "Surcharger la machine";
	}
}

String SparkCompetitionScreen::get_choice_b_text() const {
	if (finished) {
		return "Fermer la mission";
	}

	switch (current_step) {
		case 0:
			return "Sauver les civils";
		case 1:
			return "Refuser le soin";
		case 2:
			return "Battre en retraite";
		case 3:
			return "Traverser en urgence";
		default:
			return "Jouer la securite";
	}
}

String SparkCompetitionScreen::get_stats_text() const {
	return "Ressources\n"
		   "Nourriture : " + String::num_int64(food) + "\n"
		   "Medicaments : " + String::num_int64(medicine) + "\n"
		   "Moral : " + String::num_int64(morale) + "\n"
		   "Convoi : " + String::num_int64(convoy) + "\n"
		   "Soldats : " + String::num_int64(soldiers) + "\n"
		   "Temps ingenieur : " + String::num_int64(engineer_time) + "\n"
		   "Pression ennemie : " + String::num_int64(enemy_pressure) + "\n"
		   "Potentiel de cure : " + String::num_int64(cure_potential) + "\n\n"
		   "Trace des choix\n"
		   "Scientifique sauve : " + String(scientist_saved ? "Oui" : "Non") + "\n"
		   "Civils aides : " + String(civilians_supported ? "Oui" : "Non") + "\n"
		   "Ennemi soigne : " + String(enemy_treated ? "Oui" : "Non") + "\n"
		   "Renseignement obtenu : " + String(intel_gained ? "Oui" : "Non") + "\n"
		   "Pont securise : " + String(bridge_secured ? "Oui" : "Non");
}

void SparkCompetitionScreen::compute_ending(int p_final_choice) {
	if (p_final_choice == 0) {
		cure_potential += 2;
		engineer_time -= 1;
		enemy_pressure += enemy_treated ? 1 : 0;
		feedback_text = "L'ingenieur force la machine. La production monte, mais la stabilite baisse fortement.";
	} else {
		cure_potential += 1;
		feedback_text = "L'ingenieur stabilise la machine. La production est plus faible, mais la reparation reste controlee.";
	}

	const bool enough_resources = convoy >= 4 && medicine >= 1;
	const bool enough_time = engineer_time > 0;
	const bool pressure_managed = enemy_pressure <= 4;
	const bool enough_cure = cure_potential >= 5;

	happy_ending = enough_resources && enough_time && pressure_managed && enough_cure;
	finished = true;
}

void SparkCompetitionScreen::apply_choice(int p_choice) {
	if (finished) {
		if (p_choice == 0) {
			reset_game_state();
			refresh_ui();
		} else {
			get_tree()->quit();
		}
		return;
	}

	switch (current_step) {
		case 0:
			if (p_choice == 0) {
				scientist_saved = true;
				medicine -= 2;
				morale -= 1;
				cure_potential += 2;
				engineer_time += 1;
				feedback_text = "Le scientifique survit et promet d'ameliorer la machine finale, mais les civils abandonnes brisent le moral du groupe.";
			} else {
				civilians_supported = true;
				medicine -= 3;
				morale += 2;
				convoy += 1;
				feedback_text = "Les civils sont sauves. Le groupe se sent plus humain et plusieurs volontaires aident a charger le convoi.";
			}
			break;
		case 1:
			if (p_choice == 0) {
				enemy_treated = true;
				intel_gained = true;
				medicine -= 1;
				enemy_pressure -= 1;
				feedback_text = "L'ennemi blesse revele un itineraire moins expose. Personne n'est certain qu'il restera loyal.";
			} else {
				morale += 1;
				enemy_pressure += 1;
				feedback_text = "Le groupe se sent plus en securite, mais vous perdez une chance d'obtenir des informations critiques.";
			}
			break;
		case 2:
			if (p_choice == 0) {
				soldiers -= 1;
				convoy -= intel_gained ? 0 : 1;
				cure_potential += 1;
				feedback_text = "Le convoi tient la ligne. Vous perdez un soldat, mais la plupart des ressources continuent la route.";
			} else {
				convoy -= 2;
				morale -= 1;
				engineer_time -= 1;
				feedback_text = "La retraite sauve des vies, mais plusieurs caisses sont abandonnees et l'ingenieur perd un temps precieux.";
			}
			break;
		case 3:
			if (p_choice == 0) {
				bridge_secured = true;
				food -= 1;
				convoy += 1;
				enemy_pressure += 1;
				feedback_text = "Le pont improvise tient. La progression est plus lente, mais une partie du materiel est securisee.";
			} else {
				convoy -= 1;
				soldiers -= 1;
				enemy_pressure += 2;
				feedback_text = "La traversee rapide fonctionne a moitie. Vous passez, mais perdez un soldat et une caisse dans le chaos.";
			}
			break;
		default:
			compute_ending(p_choice);
			refresh_ui();
			return;
	}

	if (medicine < 0) {
		medicine = 0;
	}
	if (food < 0) {
		food = 0;
	}
	if (morale < 0) {
		morale = 0;
	}
	if (convoy < 0) {
		convoy = 0;
	}
	if (soldiers < 0) {
		soldiers = 0;
	}
	if (enemy_pressure < 0) {
		enemy_pressure = 0;
	}
	if (engineer_time < 0) {
		engineer_time = 0;
	}

	current_step += 1;
	refresh_ui();
}

void SparkCompetitionScreen::refresh_ui() {
	if (title_label != nullptr) {
		title_label->set_text(get_title_text());
	}
	if (phase_label != nullptr) {
		phase_label->set_text(get_phase_name());
	}
	if (prompt_label != nullptr) {
		prompt_label->clear();
		prompt_label->append_text(get_prompt_text());
	}
	if (feedback_label != nullptr) {
		feedback_label->clear();
		feedback_label->append_text(feedback_text);
	}
	if (stats_label != nullptr) {
		stats_label->clear();
		stats_label->append_text(get_stats_text());
	}
	if (choice_a_button != nullptr) {
		choice_a_button->set_text(get_choice_a_text());
	}
	if (choice_b_button != nullptr) {
		choice_b_button->set_text(get_choice_b_text());
	}
}

void SparkCompetitionScreen::_on_choice_a_pressed() {
	apply_choice(0);
}

void SparkCompetitionScreen::_on_choice_b_pressed() {
	apply_choice(1);
}

} // namespace game
