class UserAction < ApplicationRecord
  belongs_to :game
  belongs_to :expected_action
  belongs_to :message
end
