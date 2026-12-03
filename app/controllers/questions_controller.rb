class QuestionsController < ApplicationController
  # Sert le mp3 de la question lu à voix haute (Mistral TTS), généré et mis en
  # cache en BD au premier appel.
  def audio
    question = Question.find(params[:id])
    send_data QuestionNarrator.audio_for(question),
              type: QuestionNarrator::MIME_TYPE,
              disposition: "inline"
  rescue QuestionNarrator::MissingApiKey
    head :service_unavailable
  rescue RubyLLM::Error => e
    Rails.logger.error("question audio failed: #{e.class}: #{e.message}")
    head :bad_gateway
  end
end
