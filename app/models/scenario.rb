class Scenario < ApplicationRecord
  has_many :questions
  has_many :games
  has_many :expected_actions, -> { order(:position) }
end
