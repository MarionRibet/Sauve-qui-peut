class ScenariosController < ApplicationController
  before_action :set_game_mode, only: [ :index, :show ]

  def index
    @scenarios = Scenario.all
  end

  def show
    @scenario = Scenario.find(params[:id])
  end

  private

  # The game mode (cards / voice) is picked on the home page and carried over
  # in the session until the game is created.
  def set_game_mode
    session[:game_mode] = params[:mode] if Game::MODES.include?(params[:mode].to_s)
    @game_mode = session[:game_mode].presence_in(Game::MODES) || "cards"
  end
end
