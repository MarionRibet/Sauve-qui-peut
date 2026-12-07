class Game < ApplicationRecord
  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers
  has_many :messages
  has_many :user_actions
  has_many :expected_actions, through: :user_actions
end
