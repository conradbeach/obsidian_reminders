class CreateReminderTool < MCP::Tool
  tool_name "create_reminder"
  description <<~TEXT
    Adds a reminder to the end of the user's note for new reminders, and returns it with the time it's scheduled for.
    Times are read in the US Mountain time zone. A time without an hour is at 9am. The time can be:
    - a day and time, in either order: "tomorrow 9am", "friday 3pm", "next monday", "Oct 21 3:30pm", "2026-10-21",
      "first sunday in december", "7pm" (today, or tomorrow once it's passed), "noon"
    - from now: "in 30 minutes", "in 2 hours", "in 3 days", "in 2 weeks"
    - repeating: "every day at 8pm", "every weekday", "every monday and thursday", "every other week",
      "every 2 weeks on tuesday", "every 15th", "every 1st and 15th", "every first monday", "every last friday",
      "every october 1", "every 3 months on the third sunday"
    - repeating within dates: "every day from monday", "every day until friday", "every day from dec 1 to dec 12",
      "every 3 days for 3 weeks"
    If the time isn't understood, the tool returns an error; reword the time and try again.
  TEXT
  input_schema(
    properties: {
      text: { type: "string", description: "What to be reminded of, e.g. \"Call the dentist\"" },
      time: { type: "string", description: "When, in the forms above, e.g. \"tomorrow 9am\"" },
    },
    required: ["text", "time"],
  )

  def self.call(text:, time:, server_context:)
    addition = Reminder::Addition.new(user: server_context[:user], text:, time:)

    if (reminder = addition.save)
      MCP::Tool::Response.new([{ type: "text", text: reminder.to_json }])
    else
      MCP::Tool::Response.new([{ type: "text", text: addition.errors.full_messages.to_sentence }], error: true)
    end
  end
end
