class AddPromptReferentielToScenarios < ActiveRecord::Migration[8.1]
  def change
    add_column :scenarios, :prompt_referentiel, :text
  end
end
