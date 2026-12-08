class Game < ApplicationRecord
  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers
  has_many :messages
  has_many :user_actions
  has_many :expected_actions, through: :user_actions

  # Dernière réplique de l'IA (tout sauf le joueur) : celle à faire lire
  def last_reply
    messages.where.not(role: "user").order(:created_at).last
  end

  # Les étapes obligatoires du scénario, dans l'ordre
  def required_actions
    scenario.expected_actions.where(kind: "required")
  end

  # Les ids des étapes déjà trouvées par le joueur
  def found_action_ids
    user_actions.pluck(:expected_action_id)
  end
end
