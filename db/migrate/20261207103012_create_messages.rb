class CreateMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :messages do |t|
      t.references :game, null: false, foreign_key: true
      t.string :role
      t.text :content
      t.text :ai_reason
      t.string :status

      t.timestamps
    end
  end
end
