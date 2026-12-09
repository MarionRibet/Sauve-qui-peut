class Message < ApplicationRecord
  belongs_to :game

  ROLES = %w[user assistant]

  # Bilan d'un message sans évaluation (ex. : l'intro lue au démarrage)
  EMPTY_BILAN = {
    "validees" => [], "manquees" => [], "question" => nil, "erreurs" => [],
    "piege_declenche" => false, "incident" => "aucun", "fin_partie" => false
  }

  SPEAKERS = {
    "narrateur" => { name: "Narrateur", subtitle: "Raconte la scène", icon: "fa-book-open" }
  }

  # Synthèse vocale (text to speech)
  TTS_MODEL = "voxtral-mini-tts-latest"

  validates :role, inclusion: { in: ROLES }

  scope :chronological, -> { order(:created_at) }
  scope :from_assistant, -> { where(role: "assistant") }
  scope :from_user, -> { where(role: "user") }

  # Le texte du message, quel que soit son auteur
  def texte
    role == "user" ? content["texte"] : content["texte_a_dire"]
  end

  # Le bilan renvoyé par le LLM (vide pour un message joueur)
  def bilan
    content["bilan"] || EMPTY_BILAN
  end

  def fin_partie?
    bilan["fin_partie"] == true
  end

  def speaker
    SPEAKERS["narrateur"]
  end

  # Transforme texte_a_dire en audio mp3 (données binaires) avec la voix clonée
  def speech_audio
    RubyLLM.speak(texte,
                  model: TTS_MODEL,
                  provider: :mistral,
                  voice: ENV.fetch("MISTRAL_VOICE_ID"),
                  format: "mp3").to_blob
  end
end
