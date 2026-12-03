require "test_helper"

class AnswerGraderTest < ActiveSupport::TestCase
  test "raises MissingApiKey when MISTRAL_API_KEY is not set" do
    old_key = ENV["MISTRAL_API_KEY"]
    ENV.delete("MISTRAL_API_KEY")
    assert_raises(AnswerGrader::MissingApiKey) do
      AnswerGrader.call(question: questions(:one), transcription: "je compresse la plaie")
    end
  ensure
    ENV["MISTRAL_API_KEY"] = old_key
  end

  test "returns score 0 without calling the API when the transcription is blank" do
    ENV["MISTRAL_API_KEY"] = "fake-key-for-test"
    result = AnswerGrader.call(question: questions(:one), transcription: "  ")
    assert_equal 0, result.score
    assert_match "Aucune réponse", result.feedback
  ensure
    ENV.delete("MISTRAL_API_KEY")
  end
end
