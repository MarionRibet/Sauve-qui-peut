class ChangeContentToJsonbInMessages < ActiveRecord::Migration[8.1]
  def up
    remove_column :messages, :ai_reason
    change_column :messages, :content, :jsonb,
                  using: "jsonb_build_object('role', role, 'texte', content)"
  end

  def down
    change_column :messages, :content, :text, using: "content->>'texte'"
    add_column :messages, :ai_reason, :text
  end
end
