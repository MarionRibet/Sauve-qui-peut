# Generates (once, then cached in questions.tts_audio) the mp3 of a question
# read aloud, using Mistral's voxtral TTS through ruby_llm.
class QuestionNarrator
  class MissingApiKey < StandardError; end

  # voxtral-mini-tts-3-0: the "-latest" alias uses the old v1 tokenizer,
  # which does not support the French voice voice_592
  MODEL = ENV.fetch("MISTRAL_TTS_MODEL", "voxtral-mini-tts-3-0")
  VOICE = ENV.fetch("MISTRAL_TTS_VOICE", "voice_592") # "Marie", voix française
  FORMAT = "mp3"
  MIME_TYPE = RubyLLM::Speech::MIME_TYPES[FORMAT]

  # Returns the audio bytes of the question, generating and caching them on
  # first call.
  def self.audio_for(question)
    return question.tts_audio if question.tts_audio.present?

    raise MissingApiKey, "MISTRAL_API_KEY is not set" if ENV["MISTRAL_API_KEY"].blank?

    speech = RubyLLM.speak(question.label, model: MODEL, voice: VOICE, format: FORMAT)
    question.update!(tts_audio: speech.data)
    question.tts_audio
  end
end
