class MessagesController < ApplicationController
  def create
    @game = current_user.games.find(params[:game_id])
    audio = params[:audio]   # le fichier audio envoyé par Stimulus

    transcription = RubyLLM.transcribe(audio.tempfile.path,
                                       model: "gpt-4o-mini-transcribe",
                                       language: "fr")

    message = @game.messages.create!(role: "user",
                                     content: transcription.text,
                                     status: "pending")   # en attente d'analyse

    # ProcessMessageJob.perform_later(message)   # l'IA travaille en arrière-plan
  end
end
