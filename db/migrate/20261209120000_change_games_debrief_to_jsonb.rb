class ChangeGamesDebriefToJsonb < ActiveRecord::Migration[8.1]
  def up
    # Les anciens débriefs (texte markdown) deviennent des chaînes JSON : rien n'est perdu
    change_column :games, :debrief, :jsonb, using: "to_jsonb(debrief)"
  end

  def down
    change_column :games, :debrief, :text, using: "debrief #>> '{}'"
  end
end
