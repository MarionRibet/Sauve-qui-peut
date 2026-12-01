class CreateUseranswers < ActiveRecord::Migration[8.1]
  def change
    create_table :useranswers do |t|
      t.references :game, null: false, foreign_key: true
      t.references :question, null: false, foreign_key: true
      t.references :answer, null: false, foreign_key: true

      t.timestamps
    end
  end
end
