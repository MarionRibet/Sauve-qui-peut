class CreateQuestions < ActiveRecord::Migration[8.1]
  def change
    create_table :questions do |t|
      t.text :label
      t.references :scenario, null: false, foreign_key: true

      t.timestamps
    end
  end
end
