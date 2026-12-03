require "test_helper"

class GamesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(email: "voice@example.com", password: "password123")
    @scenario = Scenario.create!(name: "Scénario test", description: "desc", level: "moyen",
                                 image: "https://res.cloudinary.com/demo/image/upload/sample.png")
    @question = Question.create!(label: "Que faites-vous ?", explanation: "Il faut comprimer la plaie.", scenario: @scenario)
    Answer.create!(label: "Je compresse la plaie", kind: true, question: @question)
    Answer.create!(label: "J'attends les secours", kind: false, question: @question)
    @audio = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/sample.webm"), "audio/webm")
  end

  test "create with voice mode starts a voice game" do
    sign_in @user
    assert_difference "Game.count", 1 do
      post scenario_games_path(@scenario, mode: "voice")
    end
    game = Game.order(:id).last
    assert_equal "voice", game.mode
    assert_redirected_to play_game_path(game)
  end

  test "create without mode defaults to cards" do
    sign_in @user
    post scenario_games_path(@scenario)
    assert_equal "cards", Game.order(:id).last.mode
  end

  test "play renders the voice interface for voice games" do
    sign_in @user
    game = Game.create!(user: @user, scenario: @scenario, mode: "voice")
    get play_game_path(game)
    assert_response :success
    assert_select "[data-controller='voice']"
    assert_select "input[type=file][name=audio]"
    assert_select "audio[data-voice-target='questionAudio'][src*='/questions/']"
    assert_select "[data-voice-target='speak']"
  end

  test "play still renders the cards interface for cards games" do
    sign_in @user
    game = Game.create!(user: @user, scenario: @scenario, mode: "cards")
    get play_game_path(game)
    assert_response :success
    assert_select "[data-controller='answers']"
  end

  test "voice_answer transcribes, grades and stores the spoken answer" do
    sign_in @user
    game = Game.create!(user: @user, scenario: @scenario, mode: "voice")

    with_stubbed_method(VoiceTranscriber, :call, "je compresse la plaie avec une serviette") do
      with_stubbed_method(AnswerGrader, :call, AnswerGrader::Result.new(score: 2, feedback: "Bonne réponse.")) do
        assert_difference "Useranswer.count", 1 do
          post voice_answer_game_path(game), params: { audio: @audio }
        end
      end
    end

    useranswer = Useranswer.order(:id).last
    assert_equal game, useranswer.game
    assert_equal @question, useranswer.question
    assert_nil useranswer.answer
    assert_equal "je compresse la plaie avec une serviette", useranswer.transcription
    assert_equal 2, useranswer.ai_score
    assert_equal "Bonne réponse.", useranswer.ai_feedback
    assert useranswer.audio.present?, "the recording should be stored in DB"
    assert_equal "fake-webm-audio-bytes", useranswer.audio
    assert_equal "audio/webm", useranswer.audio_content_type
    assert_redirected_to play_game_path(game)
  end

  test "voice_answer without audio redirects with an alert and stores nothing" do
    sign_in @user
    game = Game.create!(user: @user, scenario: @scenario, mode: "voice")
    assert_no_difference "Useranswer.count" do
      post voice_answer_game_path(game)
    end
    assert_redirected_to play_game_path(game)
    assert_equal "Aucun enregistrement reçu, réessaie.", flash[:alert]
  end

  test "play redirects to results once every question is answered and show uses the AI score" do
    sign_in @user
    game = Game.create!(user: @user, scenario: @scenario, mode: "voice")
    Useranswer.create!(game: game, question: @question, transcription: "je compresse", ai_score: 2, ai_feedback: "ok")

    get play_game_path(game)
    assert_redirected_to game_path(game)

    get game_path(game)
    assert_response :success
    assert_select ".result-ring-score", text: "2"
    assert_select ".result-tip", count: 0
  end

  test "show lists the transcription and AI feedback for imperfect voice answers" do
    sign_in @user
    game = Game.create!(user: @user, scenario: @scenario, mode: "voice")
    Useranswer.create!(game: game, question: @question, transcription: "j'attends", ai_score: 0, ai_feedback: "Il fallait agir tout de suite.")

    get game_path(game)
    assert_response :success
    assert_select ".result-ring-score", text: "0"
    assert_select ".result-tip", count: 1
    assert_select ".result-tip-answer", /j.+attends/
    assert_select ".result-tip-answer", /Il fallait agir tout de suite\./
  end
end
