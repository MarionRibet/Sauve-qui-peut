class AddVocalFieldsToGames < ActiveRecord::Migration[8.1]
  def change
    add_column :games, :mode, :string
    add_column :games, :status, :string
    add_column :games, :started_at, :datetime
    add_column :games, :finished_at, :datetime
    add_column :games, :debrief, :text
  end
end
