class Message < ApplicationRecord
  belongs_to :game
  has_many :user_actions
end
