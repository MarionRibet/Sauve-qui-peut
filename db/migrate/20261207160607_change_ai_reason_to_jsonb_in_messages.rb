class ChangeAiReasonToJsonbInMessages < ActiveRecord::Migration[8.1]
  def up
    change_column :messages, :ai_reason, :jsonb, using: "to_jsonb(ai_reason)"
  end

  def down
    change_column :messages, :ai_reason, :text, using: "ai_reason::text"
  end
end
