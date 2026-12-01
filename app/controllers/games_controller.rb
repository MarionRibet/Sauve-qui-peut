class GamesController < ApplicationController
  def create
    @scenario = Scenario.find(params[:scenario_id])
    @game = Game.new
    @game.user = current_user
    @game.scenario = @scenario
    @game.save!
    redirect_to play_game_path(@game)
  end

  def play
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @questions = @scenario.questions
    @useranswers = @game.useranswers.pluck(:id)
    @nextquestion = @questions.where.not(id: @useranswers).order(:id).first
  end

  def answer
    @game = current_user.games.find(params[:id])
    @answer = Answer.find(params[:answer_id])

    useranswer = Useranswer.new
    useranswer.game = @game
    useranswer.question = @answer.question
    useranswer.answer = @answer
    useranswer.save!
    redirect_to play_game_path(@game)
  end
end
