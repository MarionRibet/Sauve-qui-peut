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

  # Les tours évalués par le LLM, dans l'ordre (l'intro, sans « etapes », n'en fait pas partie)
  def turns
    messages.from_assistant.chronological.map(&:content).select { |content| content["etapes"] }
  end

  # { 4 => "validee", 5 => "en_cours" } : le statut de chaque étape au DERNIER tour
  def step_statuses
    Array(turns.last&.dig("etapes")).to_h { |step| [ step["position"], step["statut"] ] }
  end

  # Positions validées au dernier tour
  def validated_positions
    step_statuses.select { |_, statut| statut == "validee" }.keys
  end

  # Positions ratées au dernier tour (manquées ou en erreur critique)
  def missed_positions
    step_statuses.select { |_, statut| %w[manquee erreur_critique].include?(statut) }.keys
  end

  # Les étapes obligatoires du scénario, dans l'ordre
  def required_actions
    expected_actions.where(kind: "required")
  end

  def finished?
    status == "finished"
  end

  BRAIN_MODEL = ENV.fetch("BRAIN_MODEL", "gpt-5.1")
  PROMPTS_DIR = Rails.root.join("db", "data", "prompts")

  # ---------- Appels au LLM ----------

  # Un tour de jeu : renvoie le Hash JSON du LLM (VoiceSchema::TURN)
  def ask_brain
    chat = RubyLLM.chat(model: BRAIN_MODEL)
    chat.with_instructions(game_system_prompt)
    chat.with_schema(VoiceSchema::TURN)
    chat.with_temperature(0.3)

    history = messages.chronological.to_a
    last_user_message = history.pop   # la réponse du joueur qu'on vient d'enregistrer

    # L'historique est la mémoire du modèle : phrase du joueur, puis JSON complet du narrateur
    history.each do |message|
      content = message.role == "user" ? message.texte : message.content.except("role").to_json
      chat.add_message(role: message.role.to_sym, content: content)
    end

    chat.ask(last_user_message.texte).parsed
  end

  # Le débrief de fin (stocké en JSON dans `debrief`), calculé sans LLM :
  # statuts du dernier tour + erreurs de tous les tours.
  # L'imprévu (kind "trap") compte comme une étape obligatoire : il arrive dans chaque partie.
  def debrief_stats
    required  = expected_actions.where(kind: %w[required trap]).pluck(:position)
    validated = required & validated_positions
    missing   = required - validated
    missed    = missing & missed_positions      # manquées ou en erreur critique
    untouched = missing - missed_positions      # jamais terminées (a_faire, en_cours)
    # Du premier coup : validée sans aucune relance
    relances = Array(turns.last&.dig("etapes")).to_h { |step| [ step["position"], step["relances"] ] }
    first_try, after_prompt = validated.partition { |position| relances[position].to_i.zero? }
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
        "erreurs_critiques" => all_errors.count { |error| error["type"] == "critique" }
      },
      "bonus" => {
        "obtenus" => names_of(bonus & validated_positions),
        "total" => bonus.size,
        "liste" => bonus.sort.map { |position| { "nom" => action_names[position], "obtenu" => validated_positions.include?(position) } }
      }
    }
  end

  # ---------- Construction des prompts ----------

  # Le meneur de jeu : prompt master + référentiel + fiche scénario, rien d'autre
  def game_system_prompt
    master = File.read(PROMPTS_DIR.join("master_prompt_libre.md"))
    [ master, referentiel_section, scenario.prompt_voice ].join("\n\n---\n\n")
  end

  # Extraits des RTN propres au scénario (db/data/prompts/referentiel-*.md)
  def referentiel_section
    "## RÉFÉRENTIEL\n#{scenario.prompt_referentiel}"
  end

  private

  # Toutes les erreurs de la partie : la somme des nouvelles_erreurs de TOUS les tours
  def all_errors
    turns.flat_map { |turn| turn["nouvelles_erreurs"] }
  end

  # { 4 => "Libérer les voies aériennes" }
  def action_names
    @action_names ||= expected_actions.pluck(:position, :name).to_h
  end

  def names_of(positions)
    positions.sort.map { |position| action_names[position] || position.to_s }
  end
end
