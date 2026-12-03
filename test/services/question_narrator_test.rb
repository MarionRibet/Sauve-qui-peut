require "test_helper"

class QuestionNarratorTest < ActiveSupport::TestCase
  test "returns the cached audio without calling the API" do
    question = questions(:one)
    question.update!(tts_audio: "CACHED-MP3")
    assert_equal "CACHED-MP3", QuestionNarrator.audio_for(question)
  end

  test "raises MissingApiKey when no audio is cached and the key is missing" do
    old_key = ENV["MISTRAL_API_KEY"]
    ENV.delete("MISTRAL_API_KEY")
    question = questions(:one)
    question.update!(tts_audio: nil)
    assert_raises(QuestionNarrator::MissingApiKey) { QuestionNarrator.audio_for(question) }
  ensure
    ENV["MISTRAL_API_KEY"] = old_key
  end
end
