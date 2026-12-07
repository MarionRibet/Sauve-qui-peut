class CreateExpectedActions < ActiveRecord::Migration[8.1]
  def change
    create_table :expected_actions do |t|
      t.references :scenario, null: false, foreign_key: true
      t.string :name
      t.text :description
      t.string :kind
      t.integer :position

      t.timestamps
    end
  end
end
