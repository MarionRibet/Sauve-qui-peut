class GamesController < ApplicationController
  def show
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @useranswers = @game.useranswers
    @score = 0
    @useranswers.each do |useranswer|
      answer = useranswer.answer
      if answer.kind == true
        @score += 2
      else
        @score
      end
    end
  end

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
      # L'intro est lue telle quelle : pas d'appel au LLM au démarrage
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

  def play
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @questions = @scenario.questions
    @answered_questions = @game.useranswers.pluck(:question_id)
    @nextquestion = @questions.where.not(id: @answered_questions).order(:id).first
    redirect_to game_path(@game) if @nextquestion.nil?
  end

  def answer
    @game = current_user.games.find(params[:id])
    answer_ids = Array(params[:game][:answer_ids]).compact_blank
    answers = Answer.where(id: answer_ids)
    answers.each do |answer|
      Useranswer.create!(game: @game, question: answer.question, answer: answer)
    end
    redirect_to play_game_path(@game)
  end

  def vocal
    @game = current_user.games.find(params[:id])
  end
end
