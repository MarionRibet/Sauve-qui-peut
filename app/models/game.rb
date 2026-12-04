class Game < ApplicationRecord
  MODES = %w[cards voice voice_auto].freeze
  VOICE_MODES = %w[voice voice_auto].freeze

  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers

  validates :mode, inclusion: { in: MODES }

  def voice?
    mode.in?(VOICE_MODES)
  end

  # mode full audio : lecture auto de la question, enregistrement auto
  # et soumission auto de la réponse
  def auto?
    mode == "voice_auto"
  end

  def cards?
    mode == "cards"
  end
end
