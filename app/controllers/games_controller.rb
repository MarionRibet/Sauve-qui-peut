class GamesController < ApplicationController
  # GET /games/:id : page de résultats.
  # Deux modes de jeu, deux affichages (voir la vue show.html.erb) :
  #   - cards : la note est ramenée sur 20, quel que soit le nombre de questions du scénario ;
  #   - vocal : la vue lit le débrief JSON déjà stocké dans `game.debrief` (voir Game#debrief_report).
  def show
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @useranswers = @game.useranswers
    @total_questions = @scenario.questions.count
    @good_answers = @useranswers.joins(:answer).where(answers: { kind: true }).count
    # Règle de trois : bonnes réponses / nombre de questions, ramené sur 20
    @score = @total_questions.zero? ? 0 : (@good_answers * 20.0 / @total_questions).round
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
end
