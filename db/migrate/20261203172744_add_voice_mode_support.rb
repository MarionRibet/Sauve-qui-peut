class AddVoiceModeSupport < ActiveRecord::Migration[8.1]
  def change
    add_column :games, :mode, :string, null: false, default: "cards"

    # Vocal mode: no multiple-choice answer is picked, the AI scores a
    # free-form spoken answer instead.
    change_column_null :useranswers, :answer_id, true
    add_column :useranswers, :transcription, :text
    add_column :useranswers, :ai_score, :integer
    add_column :useranswers, :ai_feedback, :text
  end
end
