class GamesController < ApplicationController
  # GET /games/:id : page de résultats.
  # Deux modes de jeu, une note sur 20 dans les deux cas :
  #   - cards : bonnes réponses ramenées sur 20 selon le nombre de questions ;
  #   - vocal : note calculée à partir du débrief JSON stocké dans `game.debrief` (voir #vocal_score).
  # GET /games/:id : page de résultats.
  # Deux modes de jeu, un score en pourcentage dans les deux cas :
  #   - cards : pourcentage de bonnes réponses ;
  #   - vocal : pourcentage calculé à partir du débrief JSON stocké dans `game.debrief` (voir #vocal_score).
  def show
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    if @game.mode == "cards"
      @useranswers = @game.useranswers
      @total_questions = @scenario.questions.count
      @good_answers = @useranswers.joins(:answer).where(answers: { kind: true }).count
      @score = @total_questions.zero? ? 0 : (@good_answers * 100.0 / @total_questions).round
    else
      @score = vocal_score
    end
  end

  # POST /scenarios/:scenario_id/games : démarre une partie.
  # Le paramètre `mode` (envoyé par la page d'accueil) choisit entre « cards » (quiz à cartes) et « vocal ».
  # En vocal :
  #   - `draw_trap` tire UN piège au hasard pour toute la partie (stocké dans `trap_position`) ;
  #   - on crée tout de suite le premier message du formateur avec l'introduction du scénario, sans appeler
  #     le LLM : c'est ce texte que le joueur entend au démarrage.
  def create
    @scenario = Scenario.find(params[:scenario_id])
    @game = Game.new
    @game.user = current_user
    @game.scenario = @scenario
    @game.mode = params[:mode] == "vocal" ? "vocal" : "cards"  # choisi mode de jeu en fonction du mode choisi à l'index
    @game.status = "playing"
    @game.started_at = Time.current   # ⏱ le chrono démarre ici
    @game.draw_trap if @game.mode == "vocal"   # 🎲 un seul piège par partie
    @game.save!
    if @game.mode == "cards"
      redirect_to play_game_path(@game)
    else
      # L'intro est lue telle quelle : pas d'appel au LLM au démarrage.
      # `bilan` vaut EMPTY_BILAN (aucune étape validée ni manquée) pour que les cumuls de Game fonctionnent
      # dès le premier tour, et `analyse` est nil car rien n'a encore été évalué.
    @game.messages.create!(
      role: "assistant",
      status: "done",
      content: {
        role: "assistant",
        texte_a_dire: @scenario.description,
        analyse: nil,
        bilan: Message::EMPTY_BILAN
      }
    )
      redirect_to vocal_game_path(@game)
    end
  end

  # GET /games/:id/play : affiche la prochaine question du mode « cards ».
  # La progression n'est pas stockée : la prochaine question est la première (plus petit id) qui n'a pas encore
  # de Useranswer dans cette partie. Quand il n'y en a plus, on redirige vers les résultats.
  def play
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @questions = @scenario.questions
    @answered_questions = @game.useranswers.pluck(:question_id)
    @nextquestion = @questions.where.not(id: @answered_questions).order(:id).first
    redirect_to game_path(@game) if @nextquestion.nil?
  end

  # POST /games/:id/answer : enregistre les cases cochées du mode « cards ».
  # Une question à plusieurs bonnes réponses donne plusieurs Useranswer. `compact_blank` retire la valeur
  # vide que Rails ajoute avec les cases à cocher.
  def answer
    @game = current_user.games.find(params[:id])
    answer_ids = Array(params[:game][:answer_ids]).compact_blank
    answers = Answer.where(id: answer_ids)
    answers.each do |answer|
      Useranswer.create!(game: @game, question: answer.question, answer: answer)
    end
    redirect_to play_game_path(@game)
  end

  # GET /games/:id/vocal : écran du mode vocal (micro, réplique du formateur, étapes trouvées / manquées).
  # Le contenu vient du partial games/_vocal_state, qui est remplacé en Turbo Stream à chaque tour
  # (voir MessagesController#create).
  def vocal
    @game = current_user.games.find(params[:id])
  end

  private
  # Note du mode vocal sur 20, calculée à partir des stats du débrief (voir Game#debrief_stats) :
  #   - étape obligatoire trouvée du premier coup : 1 point ;
  #   - étape obligatoire trouvée après relance : 0,5 point ;
  #   → total ramené sur 20 selon le nombre d'étapes obligatoires ;
  #   - chaque bonus obtenu : +1 ;
  #   - chaque erreur critique : -2.
  # La note reste entre 0 et 20. Les anciennes parties (débrief en texte) ont 0.
  private

  # Score du mode vocal en pourcentage, calculé à partir des stats du débrief (voir Game#debrief_stats) :
  #   - étape obligatoire trouvée du premier coup : 1 point ;
  #   - étape obligatoire trouvée après relance : 0,5 point ;
  #   → total ramené en pourcentage selon le nombre d'étapes obligatoires ;
  #   - chaque bonus obtenu : +5 % ;
  #   - chaque erreur critique : -10 %.
  # Le score reste entre 0 et 100. Les anciennes parties (débrief en texte) ont 0.
  def vocal_score
    report = @game.debrief
    return 0 unless report.is_a?(Hash)

    questions = report["questions"]
    return 0 if questions["total"].zero?

    points = questions["validees_sans_relance"]["nombre"] + 0.5 * questions["validees_avec_relance"]["nombre"]
    score = points * 100.0 / questions["total"]
    score += 5 * report["bonus"]["obtenus"].size
    score -= 10 * questions["erreurs_critiques"]
    score.round.clamp(0, 100)
  end
end
