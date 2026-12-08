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

class MessagesController < ApplicationController
  def create
    @game = current_user.games.find(params[:game_id])

    # 1. La voix du joueur devient du texte
    transcription = RubyLLM.transcribe(params[:audio].tempfile.path,
                                       model: "gpt-4o-mini-transcribe",
                                       language: "fr")

    @game.messages.create!(role: "user", status: "done",
                           content: { role: "user", texte: transcription.text })

    # 2. Le cerveau répond (on attend sa réponse : quelques secondes)
    reply = @game.ask_brain
    @game.messages.create!(role: "assistant", status: "done",
                           content: reply.merge("role" => "assistant"))

    # 3. Fin de partie : on clôture et on génère le débrief
    if reply.dig("bilan", "fin_partie")
      @game.update!(status: "finished", finished_at: Time.current)
      @game.update!(debrief: @game.ask_debrief) if @game.debrief_allowed?
    end

    redirect_to vocal_game_path(@game), status: :see_other
  end
end
