class AddPromptsToScenarios < ActiveRecord::Migration[8.1]
  def change
    add_column :scenarios, :prompt_voice, :text
    add_column :scenarios, :prompt_debrief, :text
  end
end
