class ListRemindersTool < MCP::Tool
  tool_name "list_reminders"
  description <<~TEXT
    Lists the user's reminders that have a time, soonest first, overdue ones included. A reminder is overdue once
    it's overdue_after_hours past its remind_at. Times are ISO 8601 in the US Mountain time zone.
  TEXT
  annotations(read_only_hint: true)

  def self.call(server_context:)
    user = server_context[:user]
    reminders = { overdue_after_hours: user.overdue_after_hours, reminders: user.reminders.scheduled }
    MCP::Tool::Response.new([{ type: "text", text: reminders.to_json }])
  end
end
