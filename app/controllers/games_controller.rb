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
    @nextquestion = next_question
    if @nextquestion.nil?
      redirect_to game_path(@game)
    elsif @game.voice?
      render :play_voice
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
  def voice_answer
    @game = current_user.games.find(params[:id])
    @nextquestion = next_question
    return redirect_to game_path(@game) if @nextquestion.nil?

    audio = params[:audio]
    if audio.blank?
      return redirect_to play_game_path(@game), alert: "Aucun enregistrement reçu, réessaie."
    end

    audio_bytes = audio.read
    audio.rewind

    begin
      transcription = VoiceTranscriber.call(audio_bytes, filename: audio.original_filename.to_s)
      result = AnswerGrader.call(question: @nextquestion, transcription: transcription)
    rescue VoiceTranscriber::MissingApiKey, AnswerGrader::MissingApiKey
      return redirect_to play_game_path(@game),
                     alert: "Le mode vocal n'est pas configuré (MISTRAL_API_KEY manquante)."
    rescue RubyLLM::Error => e
      Rails.logger.error("voice_answer failed: #{e.class}: #{e.message}")
      return redirect_to play_game_path(@game),
                     alert: "L'analyse de ta réponse a échoué, réessaie."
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
    redirect_to play_game_path(@game)
  end

  private

  def next_question
    @game.scenario.questions
         .where.not(id: @game.useranswers.select(:question_id))
         .order(:id)
         .first
  end
end
