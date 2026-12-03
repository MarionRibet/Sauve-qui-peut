RubyLLM.configure do |config|
  config.mistral_api_key = ENV["MISTRAL_API_KEY"]
  config.default_model = ENV.fetch("MISTRAL_CHAT_MODEL", "mistral-small-latest")
  config.default_transcription_model = ENV.fetch("MISTRAL_TRANSCRIPTION_MODEL", "voxtral-mini-latest")
  config.logger = Rails.logger
  config.log_level = Rails.env.development? ? Logger::INFO : Logger::WARN
end
