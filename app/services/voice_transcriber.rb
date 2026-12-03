# Transcribes a spoken answer (uploaded audio) into text using Mistral's
# voxtral transcription model through ruby_llm.
class VoiceTranscriber
  class MissingApiKey < StandardError; end

  MODEL = ENV.fetch("MISTRAL_TRANSCRIPTION_MODEL", "voxtral-mini-latest")

  # audio_bytes: raw bytes of the uploaded recording
  # filename: original filename, used only for its extension
  # Returns the transcribed text.
  def self.call(audio_bytes, filename: "answer.webm")
    raise MissingApiKey, "MISTRAL_API_KEY is not set" if ENV["MISTRAL_API_KEY"].blank?

    extension = File.extname(filename.to_s)
    Tempfile.create([ "voice_answer", extension.presence || ".webm" ]) do |tmp|
      tmp.binmode
      tmp.write(audio_bytes)
      tmp.flush
      RubyLLM.transcribe(
        tmp.path,
        model: MODEL,
        language: "fr",
        # Mistral context_bias: single words only, no commas/whitespace
        prompt: %w[secourisme secours urgence hémorragie pansement compressif français]
      ).text.to_s.strip
    end
  end
end
