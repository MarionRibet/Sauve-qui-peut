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
    
  end

  def answer
  end
end
