class Message < ApplicationRecord
  belongs_to :game
  has_many :user_actions

  SPEAKERS = {
    "narrateur" => { name: "Narrateur",    subtitle: "Raconte la scène",  icon: "fa-book-open" },
    # "victime"   => { name: "La victime",   subtitle: "Blessée",           icon: "fa-user-injured" },
    # "samu"      => { name: "Le 15",        subtitle: "SAMU au téléphone", icon: "fa-phone" },
    # "pompier"   => { name: "Les pompiers", subtitle: "En route",          icon: "fa-truck-medical" }
  }

  def speaker
    SPEAKERS.fetch(role, SPEAKERS["narrateur"])
  end
end
