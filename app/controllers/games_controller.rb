class GamesController < ApplicationController
  def show
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @useranswers = @game.useranswers.includes(:question, :answer)
    @score = @useranswers.sum(&:points)
  end

  def create
    @scenario = Scenario.find(params[:scenario_id])
    @game = Game.new(user: current_user, scenario: @scenario)
    @game.mode = params[:mode].presence_in(Game::MODES) || "cards"
    @game.save!
    redirect_to play_game_path(@game)
  end

  def play
    @game = current_user.games.find(params[:id])
    @scenario = @game.scenario
    @questions = @scenario.questions
    @answered_questions = @game.useranswers.pluck(:question_id)
    @nextquestion = upcoming_question
    if @nextquestion.nil?
      redirect_to game_path(@game)
    elsif @game.auto?
      # mode full auto : une seule page, aucun rechargement entre les questions
      # (iOS n'autorise audio.play() qu'après un geste utilisateur par document)
      redirect_to play_auto_game_path(@game)
    elsif @game.voice?
      render :play_voice
    end
  end

  # Page unique du mode full auto (voice_auto)
  def play_auto
    @game = current_user.games.find(params[:id])
    if upcoming_question.nil?
      redirect_to game_path(@game)
    else
      @scenario = @game.scenario
    end
  end

  # Prochaine question en JSON pour la boucle full auto (chauffe aussi le cache TTS)
  def next_question
    @game = current_user.games.find(params[:id])
    question = upcoming_question
    if question
      warm_tts(question)
      render json: question_payload(question)
    else
      render json: done_payload
    end
  end

  def answer
    @game = current_user.games.find(params[:id])
    answer_ids = Array(params[:game][:answer_ids]).compact_blank
    answers = Answer.where(id: answer_ids)
    answers.each do |answer|
      Useranswer.create!(game: @game, question: answer.question, answer: answer)
    end
    redirect_to play_game_path(@game)
  end

  # Vocal mode: receives the recorded audio, transcribes it with Mistral
  # (voxtral), grades the transcription against the correct answer stored in
  # DB with a Mistral chat model, and stores the result.
  # In JSON (full auto mode) the response carries the next question directly.
  def voice_answer
    @game = current_user.games.find(params[:id])
    @nextquestion = upcoming_question
    return respond_voice(done_payload) if @nextquestion.nil?

    audio = params[:audio]
    if audio.blank?
      return respond_voice({ error: "Aucun enregistrement reçu, réessaie." }, status: :unprocessable_entity)
    end

    audio_bytes = audio.read
    audio.rewind

    begin
      transcription = VoiceTranscriber.call(audio_bytes, filename: audio.original_filename.to_s)
      result = AnswerGrader.call(question: @nextquestion, transcription: transcription)
    rescue VoiceTranscriber::MissingApiKey, AnswerGrader::MissingApiKey
      return respond_voice({ error: "Le mode vocal n'est pas configuré (MISTRAL_API_KEY manquante)." },
                           status: :service_unavailable)
    rescue RubyLLM::Error => e
      Rails.logger.error("voice_answer failed: #{e.class}: #{e.message}")
      return respond_voice({ error: "L'analyse de ta réponse a échoué, réessaie." }, status: :bad_gateway)
    end

    Useranswer.create!(
      game: @game,
      question: @nextquestion,
      transcription: transcription,
      ai_score: result.score,
      ai_feedback: result.feedback,
      audio: audio_bytes,
      audio_content_type: audio.content_type
    )

    question = upcoming_question
    respond_voice(question ? question_payload(question) : done_payload)
  end

  private

  def upcoming_question
    @game.scenario.questions
         .where.not(id: @game.useranswers.select(:question_id))
         .order(:id)
         .first
  end

  def question_payload(question)
    {
      done: false,
      question_id: question.id,
      label: question.label,
      audio_url: question_audio_path(question),
      answered: @game.useranswers.count,
      total: @game.scenario.questions.count
    }
  end

  def done_payload
    { done: true, url: game_path(@game) }
  end

  def warm_tts(question)
    QuestionNarrator.audio_for(question)
  rescue QuestionNarrator::MissingApiKey, RubyLLM::Error => e
    Rails.logger.error("TTS warmup failed: #{e.class}: #{e.message}")
    nil
  end

  def respond_voice(payload, status: :ok)
    respond_to do |format|
      format.json { render json: payload, status: status }
      format.html do
        if payload[:error]
          redirect_to play_game_path(@game), alert: payload[:error]
        elsif payload[:done]
          redirect_to game_path(@game)
        else
          redirect_to play_game_path(@game)
        end
      end
    end
  end
end
