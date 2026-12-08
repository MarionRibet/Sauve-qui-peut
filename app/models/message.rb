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
  TTS_MODEL = "gpt-4o-mini-tts"
  TTS_VOICE = "coral"
  TTS_INSTRUCTIONS = "Parle en français, d'une voix calme, posée et rassurante, " \
                     "comme un formateur de premiers secours qui guide une mise en situation."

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

  # Transforme texte_a_dire en audio mp3 (données binaires)
  def speech_audio
    RubyLLM.speak(texte,
                  model: TTS_MODEL,
                  voice: TTS_VOICE,
                  format: "mp3",
                  provider_options: { instructions: TTS_INSTRUCTIONS }).to_blob
  end
end
