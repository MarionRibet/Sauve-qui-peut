class Game < ApplicationRecord
  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers
  has_many :messages, dependent: :destroy
  has_many :expected_actions, through: :scenario

  # Dernière réplique de l'IA : celle à afficher et à faire lire
  def last_reply
    messages.from_assistant.chronological.last
  end

  # Tous les bilans du LLM, dans l'ordre de la partie
  def bilans
    messages.from_assistant.chronological.map(&:bilan)
  end

  # Positions validées depuis le début de la partie (cumul des bilans)
  def validated_positions
    bilans.flat_map { |bilan| bilan["validees"] }.uniq
  end

  # Positions manquées depuis le début de la partie
  def missed_positions
    bilans.flat_map { |bilan| bilan["manquees"] }.uniq
  end

  # Les étapes obligatoires du scénario, dans l'ordre
  def required_actions
    expected_actions.where(kind: "required")
  end

  # Le piège tiré pour cette partie
  def trap
    expected_actions.find_by(position: trap_position)
  end

  # Tire un piège au hasard parmi ceux du scénario (nil s'il n'y en a pas)
  def draw_trap
    self.trap_position = scenario.expected_actions.where(kind: "trap").pluck(:position).sample
  end

  def finished?
    status == "finished"
  end

  BRAIN_MODEL = "gpt-4.1-mini"
  PROMPTS_DIR = Rails.root.join("db", "data", "prompts")
  DATA_MARKER = "# DONNÉES INJECTÉES PAR L'APPLICATION"

  # ---------- Appels au LLM ----------

  # Un tour de jeu : renvoie le Hash JSON du LLM
  def ask_brain
    chat = RubyLLM.chat(model: BRAIN_MODEL)
    chat.with_instructions(game_system_prompt)
    chat.with_schema(BrainSchema::TURN)

    history = messages.chronological.to_a
    last_user_message = history.pop   # la réponse du joueur qu'on vient d'enregistrer

    history.each do |message|
      content = message.role == "user" ? message.texte : message.content.except("role").to_json
      chat.add_message(role: message.role.to_sym, content: content)
    end

    chat.ask(last_user_message.texte).content
  end

  # Le débrief de fin : renvoie le texte markdown
  def ask_debrief
    chat = RubyLLM.chat(model: BRAIN_MODEL)
    chat.with_instructions(debrief_system_prompt)
    chat.with_schema(BrainSchema::DEBRIEF)

    transcript = messages.chronological.map do |message|
      "#{message.role == 'user' ? 'Joueur' : 'Formateur'} : #{message.texte}"
    end.join("\n")

    chat.ask("Voici la conversation de la partie :\n\n#{transcript}\n\nRédige le débrief.").content["debrief"]
  end

  # Le débrief n'est pas généré si la partie s'est arrêtée sur une vraie urgence ou une détresse
  def debrief_allowed?
    bilans.none? { |bilan| %w[vraie_urgence detresse].include?(bilan["incident"]) }
  end

  # ---------- Construction des prompts ----------

  def game_system_prompt
    master = File.read(PROMPTS_DIR.join("prompt-master-voice.md"))
    [master.split(DATA_MARKER).first, DATA_MARKER, scenario_section, referentiel_section, state_prompt].join("\n\n")
  end

  def debrief_system_prompt
    [scenario.prompt_debrief.split(DATA_MARKER).first, DATA_MARKER, scenario_section, referentiel_section, final_state_prompt].join("\n\n")
  end

  def scenario_section
    <<~TEXT
      ## SCÉNARIO
      #{scenario.name}

      ### INTRODUCTION (déjà lue au joueur)
      #{scenario.description}

      ### FICHE
      #{scenario.prompt_voice}
    TEXT
  end

  def referentiel_section
    "## RÉFÉRENTIEL\nNon fourni pour le moment : appuie-toi uniquement sur la fiche."
  end

  # L'ÉTAT envoyé à chaque tour (cumul de tous les bilans)
  def state_prompt
    <<~TEXT
      ## ÉTAT
      - Étapes validées (positions) : #{list_or_none(validated_positions)}
      - Étapes manquées (positions) : #{list_or_none(missed_positions)}
      - Dernière question posée, par position : #{list_or_none(last_questions.map { |position, type| "#{position} → #{type}" }, " ; ")}
      - Erreurs relevées : #{list_or_none(all_errors, " ; ")}
      - Piège de la partie (position) : #{trap_position || "aucun"}
      - Piège déjà déclenché : #{bilans.any? { |bilan| bilan["piege_declenche"] } ? "oui" : "non"}
      - Hors-sujet : #{bilans.count { |bilan| bilan["incident"] == "hors_sujet" }} / 3
      - Échanges : #{messages.from_user.count}
    TEXT
  end

  # L'ÉTAT FINAL envoyé pour le débrief
  def final_state_prompt
    bonus_positions = expected_actions.where(kind: "bonus").pluck(:position)
    relances = last_questions.reject { |_position, type| type == "orientation" }
    stopped = bilans.any? { |bilan| bilan["incident"] == "arret_demande" }

    <<~TEXT
      ## ÉTAT FINAL
      - Fin de partie : #{stopped ? "arret_demande" : "normale"}
      - Étapes validées (positions) : #{list_or_none(validated_positions)}
      - Étapes manquées (positions) : #{list_or_none(missed_positions)}
      - Relances nécessaires, par position : #{list_or_none(relances.map { |position, type| "#{position} → #{type}" }, " ; ")}
      - Bonus obtenus : #{list_or_none(bonus_positions & validated_positions)} / non obtenus : #{list_or_none(bonus_positions - validated_positions)}
      - Erreurs relevées (avec détail) : #{list_or_none(all_errors, " ; ")}
      - Piège joué (position) : #{trap_position || "aucun"}
    TEXT
  end

  private

  # { 2 => "relance_1", 4 => "orientation" } : la dernière question posée pour chaque position
  def last_questions
    bilans.each_with_object({}) do |bilan, result|
      question = bilan["question"]
      result[question["position"]] = question["type"] if question
    end
  end

  def all_errors
    bilans.flat_map { |bilan| bilan["erreurs"] }.map do |error|
      "#{error['position']} #{error['type']} (#{error['detail']})"
    end
  end

  def list_or_none(items, separator = ", ")
    items.empty? ? "aucune" : items.join(separator)
  end
end
