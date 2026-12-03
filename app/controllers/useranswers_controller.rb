class UseranswersController < ApplicationController
  # Sert l'enregistrement vocal de l'utilisateur (stocké en BD), limité aux
  # réponses de ses propres parties.
  def audio
    useranswer = Useranswer.joins(game: :user).where(games: { user_id: current_user.id }).find(params[:id])
    if useranswer.audio.present?
      send_data useranswer.audio,
                type: useranswer.audio_content_type.presence || "audio/webm",
                disposition: "inline"
    else
      head :not_found
    end
  end
end
