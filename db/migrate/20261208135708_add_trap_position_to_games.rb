class AddTrapPositionToGames < ActiveRecord::Migration[8.1]
  def change
    add_column :games, :trap_position, :integer
  end
end
