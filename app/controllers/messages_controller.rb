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
    #    (aussi si le LLM a oublié fin_partie alors que toutes les étapes sont closes)
    if reply.dig("bilan", "fin_partie") || @game.all_steps_closed?
      @game.update!(status: "finished", finished_at: Time.current)
      @game.update!(debrief: @game.debrief_report) if @game.debrief_allowed?
    end

    respond_to do |format|
      # Turbo : on remplace seulement le bloc #vocal-state, sans recharger la page
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("vocal-state",
                                                  partial: "games/vocal_state",
                                                  locals: { game: @game })
      end
      # Secours si JavaScript est désactivé
      format.html { redirect_to vocal_game_path(@game), status: :see_other }
    end
  end

  # GET /games/:game_id/messages/:id/speech : renvoie l'audio de la réplique
  def speech
    game = current_user.games.find(params[:game_id])
    message = game.messages.from_assistant.find(params[:id])

    send_data message.speech_audio, type: "audio/mpeg", disposition: "inline"
  end
end
