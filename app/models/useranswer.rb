class Useranswer < ApplicationRecord
  belongs_to :game
  belongs_to :question
  # nil in vocal mode: the answer is scored by the AI, not picked from a list
  belongs_to :answer, optional: true

  # Points contributed to the game score: 2 for a correct multiple-choice
  # answer, the AI score (0-2) for a vocal answer.
  def points
    answer ? (answer.kind ? 2 : 0) : (ai_score || 0)
  end
end
