class MessagesController < ApplicationController
  def create
    @game = current_user.games.find(params[:game_id])
    audio = params[:audio]   # le fichier audio envoyé par Stimulus

    transcription = RubyLLM.transcribe(audio.tempfile.path,
                                       model: "gpt-4o-mini-transcribe",
                                       language: "fr")

    @message = @game.messages.create!(role: "user",
                                      content: transcription.text,
                                      status: "transcribed")
  # rescue RubyLLM::Error
  #   render turbo_stream: turbo_stream.append("messages",
  #     helpers.tag.p("Je n'ai pas compris, réessaie.", class: "message message-error"))
  end
end
