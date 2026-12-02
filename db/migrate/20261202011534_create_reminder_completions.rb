class CreateReminderCompletions < ActiveRecord::Migration[8.1]
  def change
    create_table :reminder_completions do |t|
      t.references :user, null: false, foreign_key: true, index: false
      # No foreign key: reminders are deleted with delete_all once they leave the vault, and their completions stay.
      t.references :reminder, null: false, foreign_key: false
      t.string :text, null: false
      t.string :note_path, null: false
      t.string :heading
      t.timestamps
      t.index [:user_id, :created_at]
    end
  end
end
