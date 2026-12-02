class AddBlockIdToReminderCompletions < ActiveRecord::Migration[8.1]
  def change
    add_column :reminder_completions, :block_id, :string
  end
end
