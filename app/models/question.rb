class Question < ApplicationRecord
  belongs_to :scenario
  has_many :answers
  has_many :useranswers
  has_many :games, through: :useranswers

  def correct_answers
    answers.where(kind: true)
  end
end
