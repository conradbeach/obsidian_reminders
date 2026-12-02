class ReplaceShowTodayOnlyWithReminderFilter < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :reminder_filter, :string, null: false, default: "all"
    execute "UPDATE users SET reminder_filter = 'today' WHERE show_today_only"
    remove_column :users, :show_today_only
  end

  def down
    add_column :users, :show_today_only, :boolean, null: false, default: false
    execute "UPDATE users SET show_today_only = TRUE WHERE reminder_filter = 'today'"
    remove_column :users, :reminder_filter
  end
end
