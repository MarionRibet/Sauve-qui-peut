class AddVocalFieldsToScenarios < ActiveRecord::Migration[8.1]
  def change
    add_column :scenarios, :victim_sheet, :text
    add_column :scenarios, :target_duration, :integer
  end
end
