class CompleteReminderTool < MCP::Tool
  tool_name "complete_reminder"
  description <<~TEXT
    Marks a reminder done, by its id from list_reminders: a repeating reminder moves on to its next time, and any
    other is checked off in its note.
  TEXT
  input_schema(properties: { id: { type: "integer" } }, required: ["id"])

  def self.call(id:, server_context:)
    user = server_context[:user]
    user.reminders.find(id).complete(by: user)
    MCP::Tool::Response.new([{ type: "text", text: "Marked done." }])
  rescue ActiveRecord::RecordNotFound
    MCP::Tool::Response.new([{ type: "text", text: "No reminder of yours has id #{id}." }], error: true)
  end
end
