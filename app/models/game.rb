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

  # Filet de sécurité : toutes les étapes obligatoires et le piège sont validés ou manqués
  def all_steps_closed?
    closed = validated_positions | missed_positions
    expected = required_actions.pluck(:position)
    expected << trap_position if trap_position
    expected.any? && (expected - closed).empty?
  end

  BRAIN_MODEL = ENV.fetch("BRAIN_MODEL", "gpt-5.1")
  MAX_EXCHANGES = 50   # nombre d'échanges au-delà duquel le formateur doit terminer la partie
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

    chat.ask(last_user_message.texte).parsed
  end

  # Le débrief de fin : un Hash (stocké en JSON) = stats calculées par l'app + conseils du LLM
  def debrief_report
    debrief_stats.merge("conseils" => ask_advice)
  end

  # Les stats de la partie, calculées sans LLM à partir des bilans
  def debrief_stats
    required  = required_actions.pluck(:position)
    validated = required & validated_positions
    missing   = required - validated
    missed    = missing & reached_positions     # posées au joueur et ratées
    untouched = missing - reached_positions     # jamais posées
    results   = first_results
    # Du premier coup : la première évaluation de l'étape était déjà « validée »
    first_try, after_prompt = validated.partition { |position| first_try?(position, results) }
    bonus = expected_actions.where(kind: "bonus").pluck(:position)

    {
      "questions" => {
        "total" => required.size,
        "validees" => validated.size,
        "non_validees" => { "nombre" => missing.size, "etapes" => names_of(missing) },
        "manquees" => { "nombre" => missed.size, "etapes" => names_of(missed) },
        "non_abordees" => { "nombre" => untouched.size, "etapes" => names_of(untouched) },
        "validees_sans_relance" => { "nombre" => first_try.size, "etapes" => names_of(first_try) },
        "validees_avec_relance" => { "nombre" => after_prompt.size, "etapes" => names_of(after_prompt) },
        "erreurs_critiques" => bilans.flat_map { |bilan| bilan["erreurs"] }.count { |error| error["type"] == "critique" }
      },
      # Pour la vue : chaque étape obligatoire avec son statut
      "etapes" => required.map do |position|
        statut = if validated.include?(position) then "validee"
                 elsif missed.include?(position) then "manquee"
                 else "non_abordee"
                 end
        { "position" => position, "nom" => action_names[position], "statut" => statut }
      end,
      "piege" => trap_stats,
      "bonus" => {
        "obtenus" => names_of(bonus & validated_positions),
        "total" => bonus.size,
        "liste" => bonus.sort.map { |position| { "nom" => action_names[position], "obtenu" => validated_positions.include?(position) } }
      }
    }
  end

  # Les conseils : un appel au LLM, seulement s'il y a des étapes à conseiller
  def ask_advice
    return [] if advice_positions.empty?

    chat = RubyLLM.chat(model: BRAIN_MODEL)
    chat.with_instructions(debrief_system_prompt)
    chat.with_schema(BrainSchema::DEBRIEF)

    transcript = messages.chronological.map do |message|
      "#{message.role == 'user' ? 'Joueur' : 'Formateur'} : #{message.texte}"
    end.join("\n")

    advice = chat.ask("Voici la conversation de la partie :\n\n#{transcript}\n\nRédige les conseils.").parsed["conseils"]
    text_by_position = advice.to_h { |item| [ item["position"], item["conseil"] ] }

    # Le nom de l'étape et le type d'erreur viennent de l'app, pas du LLM
    advice_positions.map do |position|
      { "position" => position, "etape" => action_names[position],
        "types" => errors_by_position[position]&.uniq || [ "manquee" ],
        "conseil" => text_by_position[position] }
    end
  rescue StandardError => error
    # Si le LLM échoue, on garde quand même les stats
    Rails.logger.error("Conseils du débrief impossibles : #{error.message}")
    []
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
      #{voice_sheet}
    TEXT
  end

  # Extraits des RTN propres au scénario (db/data/prompts/referentiel-*.md)
  def referentiel_section
    referentiel = scenario.prompt_referentiel.presence ||
                  "Non fourni pour le moment : appuie-toi uniquement sur la fiche."
    "## RÉFÉRENTIEL\n#{referentiel}"
  end

  # L'ÉTAT envoyé à chaque tour (cumul de tous les bilans)
  def state_prompt
    <<~TEXT
      ## ÉTAT
      - Étapes validées (positions) : #{list_or_none(validated_positions)}
      - Étapes manquées (positions) : #{list_or_none(missed_positions)}
      - Étapes obligatoires encore ouvertes : #{list_or_none(named(open_required))}
      - Prochaine étape à ouvrir (plus petite position) : #{open_required.min ? named([ open_required.min ]).first : "aucune"}
      - Dernière question posée, par position : #{list_or_none(last_questions.map { |position, type| "#{position} → #{type}" }, " ; ")}
      - Erreurs relevées : #{list_or_none(all_errors, " ; ")}
      - Piège de la partie (position et nom) : #{trap ? "#{trap.position} (#{trap.name})" : "aucun"}
      - Piège déjà déclenché : #{bilans.any? { |bilan| bilan["piege_declenche"] } ? "oui" : "non"}
      - Échanges : #{messages.from_user.count} (maximum : #{MAX_EXCHANGES})
      #{trap_pending_line}
    TEXT
  end

  # L'ÉTAT FINAL envoyé pour le débrief
  def final_state_prompt
    stopped = bilans.any? { |bilan| bilan["incident"] == "arret_demande" }

    <<~TEXT
      ## ÉTAT FINAL
      - Fin de partie : #{stopped ? "arret_demande" : "normale"}
      - Étapes validées : #{list_or_none(named(validated_positions), " ; ")}
      - Étapes manquées : #{list_or_none(named(missed_positions), " ; ")}
      - Erreurs relevées (avec détail) : #{list_or_none(all_errors, " ; ")}
      - Positions à conseiller : #{list_or_none(named(advice_positions), " ; ")}
    TEXT
  end

  # [4, 5] => ["4 (Libérer les voies aériennes)", "5 (Rechercher la respiration)"]
  def named(positions)
    names = expected_actions.pluck(:position, :name).to_h
    positions.sort.map { |position| names[position] ? "#{position} (#{names[position]})" : position.to_s }
  end

  private

  # Toutes les étapes sont closes mais le piège n'a jamais été joué : on force son annonce
  def trap_pending_line
    return unless trap && open_required.empty? && bilans.none? { |bilan| bilan["piege_declenche"] }

    "- ACTION OBLIGATOIRE : toutes les étapes obligatoires sont closes mais le piège (#{trap.position}) n'a pas été déclenché. " \
    "Tu annonces le piège maintenant. Tu ne termines pas la partie."
  end

  # Étapes obligatoires ni validées ni manquées
  def open_required
    required_actions.pluck(:position) - validated_positions - missed_positions
  end

  # { 5 => "partiel", 4 => "validee" } : le premier résultat évalué pour chaque étape
  def first_results
    messages.from_assistant.chronological.each_with_object({}) do |message, results|
      Array(message.content.dig("analyse", "etapes")).each do |step|
        results[step["position"]] ||= step["resultat"]
      end
    end
  end

  # Du premier coup = la première évaluation de l'étape est déjà « validée ».
  # On ne se fie pas à l'étiquette « relance » du LLM, qui la met parfois sur une première question.
  def first_try?(position, results)
    return results[position] == "validee" if results[position]

    true # pas d'évaluation : l'étape n'a reçu aucune réponse insuffisante
  end

  # La fiche sans les pièges qui ne sont pas ceux de la partie : le LLM ne peut plus
  # confondre leurs déclencheurs. Sans piège tiré, aucun piège n'est montré.
  def voice_sheet
    parts = scenario.prompt_voice.split(/^(?=### position : \d+)/)
    parts.reject do |part|
      match = part.match(/\A### position : (\d+)/)
      match && part.include?("**kind :** trap") && match[1].to_i != trap_position
    end.join
  end

  # Les étapes à conseiller : obligatoires ou piège non validés ET abordées avec le joueur, plus toute
  # étape avec une erreur. Un bonus non obtenu n'est pas une erreur. Une étape jamais évaluée
  # (partie arrêtée avant) ne reçoit pas de conseil.
  def advice_positions
    adviceable = required_actions.pluck(:position) | [ trap_position ].compact
    open_steps = (adviceable & reached_positions) - validated_positions
    (open_steps | errors_by_position.keys).sort
  end

  # Les positions réellement abordées : évaluées dans un tour, ou déclarées manquées
  def reached_positions
    evaluated = messages.from_assistant.chronological.flat_map do |message|
      Array(message.content.dig("analyse", "etapes")).map { |step| step["position"] }
    end
    evaluated | missed_positions
  end

  # { 4 => ["critique", "ordre"] }
  def errors_by_position
    bilans.flat_map { |bilan| bilan["erreurs"] }
          .group_by { |error| error["position"] }
          .transform_values { |errors| errors.map { |error| error["type"] } }
  end

  def trap_stats
    return nil unless trap

    { "nom" => trap.name, "description" => trap.description,
      "declenche" => bilans.any? { |bilan| bilan["piege_declenche"] },
      "valide" => validated_positions.include?(trap.position) }
  end

  # { 4 => "Libérer les voies aériennes" }
  def action_names
    @action_names ||= expected_actions.pluck(:position, :name).to_h
  end

  def names_of(positions)
    positions.sort.map { |position| action_names[position] || position.to_s }
  end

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
