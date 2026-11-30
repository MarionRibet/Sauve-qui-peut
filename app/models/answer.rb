class Answer < ApplicationRecord
  belongs_to :question
  has_many :useranswers
  has_many :games, through: :useranswers
end
