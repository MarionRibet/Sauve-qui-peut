class CreateScenarios < ActiveRecord::Migration[8.1]
  def change
    create_table :scenarios do |t|
      t.string :name
      t.text :description
      t.string :level
      t.text :advice
      t.string :image
      t.timestamps
    end
  end
end
