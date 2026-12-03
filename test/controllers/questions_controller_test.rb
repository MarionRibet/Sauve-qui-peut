require "test_helper"

class QuestionsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "audio serves the cached TTS mp3 of the question" do
    sign_in users(:one)
    question = questions(:one)
    question.update!(tts_audio: "FAKE-MP3-BYTES")

    get question_audio_path(question)
    assert_response :success
    assert_equal "audio/mpeg", response.media_type
    assert_equal "FAKE-MP3-BYTES", response.body
  end

  test "audio generates and caches the TTS audio on first call" do
    sign_in users(:one)
    question = questions(:one)
    question.update!(tts_audio: nil)

    with_stubbed_method(QuestionNarrator, :audio_for, "GENERATED-MP3") do
      get question_audio_path(question)
    end
    assert_response :success
    assert_equal "GENERATED-MP3", response.body
  end

  test "audio returns 503 when the API key is missing" do
    sign_in users(:one)
    old_key = ENV["MISTRAL_API_KEY"]
    ENV.delete("MISTRAL_API_KEY")
    get question_audio_path(questions(:one))
    assert_response :service_unavailable
  ensure
    ENV["MISTRAL_API_KEY"] = old_key
  end
end
