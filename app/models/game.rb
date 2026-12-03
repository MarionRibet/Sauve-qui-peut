class Game < ApplicationRecord
  MODES = %w[cards voice].freeze

  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers

  validates :mode, inclusion: { in: MODES }

  def voice?
    mode == "voice"
  end

  def cards?
    !voice?
  end
end
