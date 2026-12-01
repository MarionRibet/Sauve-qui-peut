class ScenariosController < ApplicationController
  def show
    @scenario = Scenario.find(params[:id])
  end
end
