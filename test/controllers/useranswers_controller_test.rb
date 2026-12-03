require "test_helper"

class UseranswersControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:one)
    @game = Game.create!(user: @user, scenario: scenarios(:one), mode: "voice")
    @useranswer = Useranswer.create!(
      game: @game,
      question: questions(:one),
      transcription: "je compresse",
      ai_score: 2,
      audio: "FAKE-AUDIO-BYTES",
      audio_content_type: "audio/webm"
    )
  end

  test "audio serves the stored recording of the current user" do
    sign_in @user
    get useranswer_audio_path(@useranswer)
    assert_response :success
    assert_equal "audio/webm", response.media_type
    assert_equal "FAKE-AUDIO-BYTES", response.body
  end

  test "audio is not accessible for another user's game" do
    sign_in users(:two)
    get useranswer_audio_path(@useranswer)
    assert_response :not_found
  end

  test "audio returns 404 when no recording is stored" do
    sign_in @user
    bare = Useranswer.create!(game: @game, question: questions(:two), transcription: "rien", ai_score: 0)
    get useranswer_audio_path(bare)
    assert_response :not_found
  end
end
