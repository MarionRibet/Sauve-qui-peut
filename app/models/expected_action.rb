class ExpectedAction < ApplicationRecord
  belongs_to :scenario
  has_many :user_actions
end
