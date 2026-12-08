class DropUserActions < ActiveRecord::Migration[8.1]
  def change
    drop_table :user_actions do |t|
      t.references :game, null: false, foreign_key: true
      t.references :expected_action, null: false, foreign_key: true
      t.references :message, null: false, foreign_key: true
      t.timestamps
    end
  end
end
