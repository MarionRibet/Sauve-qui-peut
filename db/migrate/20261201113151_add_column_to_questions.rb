class AddColumnToQuestions < ActiveRecord::Migration[8.1]
  def change
    add_column :questions, :explanation, :text
  end
end
