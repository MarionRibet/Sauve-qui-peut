require "test_helper"

class VoiceTranscriberTest < ActiveSupport::TestCase
  test "raises MissingApiKey when MISTRAL_API_KEY is not set" do
    old_key = ENV["MISTRAL_API_KEY"]
    ENV.delete("MISTRAL_API_KEY")
    assert_raises(VoiceTranscriber::MissingApiKey) do
      VoiceTranscriber.call("fake-bytes", filename: "sample.webm")
    end
  ensure
    ENV["MISTRAL_API_KEY"] = old_key
  end
end
