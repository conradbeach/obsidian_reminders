require "rails_helper"

RSpec.describe "MCP" do
  def post_mcp(body, token:, headers: {})
    post "/mcp", params: body.merge(jsonrpc: "2.0", id: 1).to_json,
      headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json",
                 "Accept" => "application/json, text/event-stream" }.merge(headers)
  end

  def call_tool(name, arguments = {}, token:)
    post_mcp({ method: "tools/call", params: { name:, arguments: } }, token:,
      headers: { "MCP-Protocol-Version" => "2025-06-18" })
    response.parsed_body["result"]
  end

  describe "authentication" do
    context "without a token" do
      it "is refused" do
        post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
          headers: { "Content-Type" => "application/json" }

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with a wrong token" do
      it "is refused" do
        create(:user)

        post_mcp({ method: "tools/list" }, token: "wrong")

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with an empty token" do
      it "is refused" do
        create(:user)

        post_mcp({ method: "tools/list" }, token: "")

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET /mcp" do
    it "is answered by the MCP server as not allowed, since it opens no event stream" do
      user = create(:user)

      get "/mcp", headers: { "Authorization" => "Bearer #{user.api_token}", "Accept" => "text/event-stream" }

      expect(response).to have_http_status(:method_not_allowed)
      expect(response.parsed_body.dig("error", "message")).to eq("Method not allowed")
    end
  end

  describe "a tool that raises" do
    it "reports the exception and answers with a generic error" do
      user = create(:user, note_folders: ["Tabitha"])
      reminder = create(:reminder, note_path: "Tabitha/Errands.md")
      error = RuntimeError.new("Vault unreadable")
      allow_any_instance_of(Reminder).to receive(:complete).and_raise(error) # rubocop:disable RSpec/AnyInstance
      allow(Rails.error).to receive(:report)

      call_tool("complete_reminder", { id: reminder.id }, token: user.api_token)

      expect(Rails.error).to have_received(:report).with(error, context: anything)
      expect(response.parsed_body.dig("error", "message")).to include("Internal error")
    end
  end

  describe "initialize" do
    it "names the server" do
      user = create(:user)

      post_mcp({ method: "initialize",
                 params: { protocolVersion: "2025-06-18", capabilities: {},
                           clientInfo: { name: "Claude", version: "1" } } },
        token: user.api_token)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig("result", "serverInfo", "name")).to eq("obsidian_reminders")
    end
  end

  describe "create_reminder" do
    around do |example|
      Dir.mktmpdir do |dir|
        original_path = Rails.configuration.x.vault_path
        Rails.configuration.x.vault_path = dir
        example.run
      ensure
        Rails.configuration.x.vault_path = original_path
      end
    end

    let(:inbox) { Pathname(Rails.configuration.x.vault_path).join("Tabitha/Inbox.md") }

    it "adds the reminder to the end of the user's note and returns it" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      user = create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")

      result = call_tool("create_reminder", { text: "Call the dentist", time: "tomorrow 9am" }, token: user.api_token)

      reminder = Reminder.sole
      expect(inbox.read).to eq("- [ ] Call the dentist (@tomorrow 9am) ^#{reminder.block_id}\n")
      expect(reminder.remind_at).to eq(Time.zone.parse("2026-10-20 09:00"))
      expect(result["isError"]).to be(false)
      expect(JSON.parse(result.dig("content", 0, "text")))
        .to include("id" => reminder.id, "text" => "Call the dentist", "remind_at" => "2026-10-20T09:00:00.000-06:00")
    end

    context "when the time isn't understood" do
      it "returns the error and adds nothing" do
        user = create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")

        result = call_tool("create_reminder", { text: "Call the dentist", time: "whenever" }, token: user.api_token)

        expect(result["isError"]).to be(true)
        expect(result.dig("content", 0, "text")).to eq("Needs a clearer time. Couldn't understand “whenever”.")
        expect(Reminder.count).to eq(0)
        expect(inbox).to_not exist
      end
    end
  end

  describe "list_reminders" do
    it "returns the user's scheduled reminders, soonest first, and their overdue hours" do
      user = create(:user, note_folders: ["Tabitha"], overdue_after_hours: 6)
      later = create(:reminder, note_path: "Tabitha/Errands.md", line: "Renew passport (@Dec 1)",
        remind_at: 2.days.from_now)
      sooner = create(:reminder, note_path: "Tabitha/Errands.md", line: "Pay rent (@Oct 1)", remind_at: 2.days.ago)
      create(:reminder, note_path: "Tabitha/Errands.md", line: "Water (@whenever)", remind_at: nil)
      create(:reminder, note_path: "Conrad/Errands.md", line: "Change the oil (@tomorrow)")

      result = call_tool("list_reminders", token: user.api_token)

      listed = JSON.parse(result.dig("content", 0, "text"))
      expect(listed["overdue_after_hours"]).to eq(6)
      expect(listed["reminders"].pluck("id")).to eq([sooner.id, later.id])
    end
  end

  describe "complete_reminder" do
    it "marks the user's reminder done" do
      user = create(:user, note_folders: ["Tabitha"])
      reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "Call the dentist (@friday)")

      result = call_tool("complete_reminder", { id: reminder.id }, token: user.api_token)

      expect(result["isError"]).to be(false)
      expect(reminder.reload.completed_at).to be_present
      expect(user.completions.sole.text).to eq("Call the dentist")
    end

    context "when the reminder isn't the user's" do
      it "returns an error and leaves the reminder alone" do
        user = create(:user, note_folders: ["Tabitha"])
        reminder = create(:reminder, note_path: "Conrad/Errands.md")

        result = call_tool("complete_reminder", { id: reminder.id }, token: user.api_token)

        expect(result["isError"]).to be(true)
        expect(result.dig("content", 0, "text")).to eq("No reminder of yours has id #{reminder.id}.")
        expect(reminder.reload.completed_at).to be_nil
      end
    end
  end

  describe "a request on the sessionless 2026-07-28 protocol" do
    it "is answered with the tool's result" do
      user = create(:user, note_folders: ["Tabitha"])
      reminder = create(:reminder, note_path: "Tabitha/Errands.md")

      meta = { "io.modelcontextprotocol/protocolVersion" => "2026-07-28",
               "io.modelcontextprotocol/clientCapabilities" => {} }
      headers = { "MCP-Protocol-Version" => "2026-07-28", "Mcp-Method" => "tools/call", "Mcp-Name" => "list_reminders" }

      post_mcp({ method: "tools/call", params: { name: "list_reminders", arguments: {}, _meta: meta } },
        token: user.api_token, headers:)

      expect(response).to have_http_status(:ok)
      listed = JSON.parse(response.parsed_body.dig("result", "content", 0, "text"))
      expect(listed["reminders"].pluck("id")).to eq([reminder.id])
    end
  end
end
