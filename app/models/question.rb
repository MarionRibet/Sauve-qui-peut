class Question < ApplicationRecord
  belongs_to :scenario
  has_many :answers
  has_many :useranswers
  has_many :games, through: :useranswers
end
