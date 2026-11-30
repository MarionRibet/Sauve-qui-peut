class Scenario < ApplicationRecord
  has_many :questions
  has_many :games
end
