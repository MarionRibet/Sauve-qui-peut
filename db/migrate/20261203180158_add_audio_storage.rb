class AddAudioStorage < ActiveRecord::Migration[8.1]
  def change
    # mp3 généré par Mistral TTS (voxtral) pour lire la question à voix haute,
    # mis en cache au premier appel
    add_column :questions, :tts_audio, :binary

    # enregistrement vocal de l'utilisateur, stocké en BD
    add_column :useranswers, :audio, :binary
    add_column :useranswers, :audio_content_type, :string
  end
end
