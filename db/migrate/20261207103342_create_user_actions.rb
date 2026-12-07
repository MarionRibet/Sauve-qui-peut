class CreateUserActions < ActiveRecord::Migration[8.1]
  def change
    create_table :user_actions do |t|
      t.references :game, null: false, foreign_key: true
      t.references :expected_action, null: false, foreign_key: true
      t.references :message, null: false, foreign_key: true

      t.timestamps
    end
  end
end
