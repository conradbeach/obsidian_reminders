require "rails_helper"

RSpec.describe "Reminders" do
  describe "GET /" do
    it "lists upcoming reminders grouped by day, soonest first" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      sign_in create(:user, note_folders: ["Tabitha"])
      create(:reminder, line: "Renew passport (@Dec 1)", remind_at: Time.zone.parse("2026-12-01 08:00"))
      create(:reminder, line: "Call the dentist (@tomorrow 9am)", remind_at: Time.zone.parse("2026-10-20 09:00"))

      get root_path

      upcoming = response.parsed_body.css("#upcoming-reminders h2, #upcoming-reminders li p.font-medium").map(&:text)
      expect(upcoming).to eq(["Tomorrow", "Call the dentist", "Tue, Dec 1", "Renew passport"])
    end

    it "leaves out overdue reminders and other users' reminders" do
      sign_in create(:user, note_folders: ["Tabitha"])
      create(:reminder, note_path: "Tabitha/Errands.md", line: "Pay rent (@Oct 1)", remind_at: 2.days.ago)
      create(:reminder, note_path: "Conrad/Errands.md", line: "Change the oil (@tomorrow)", remind_at: 1.day.from_now)

      get root_path

      expect(response.parsed_body.css("#upcoming-reminders li")).to be_empty
    end

    it "keeps past reminders on their day until they're overdue" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      sign_in create(:user, note_folders: ["Tabitha"], overdue_after_hours: 24)
      create(:reminder, line: "Call the dentist (@9am)", remind_at: Time.zone.parse("2026-10-19 09:00"))
      create(:reminder, line: "Water the plants (@yesterday 8pm)", remind_at: Time.zone.parse("2026-10-18 20:00"))

      get root_path

      upcoming = response.parsed_body.css("#upcoming-reminders h2, #upcoming-reminders li p.font-medium")
      expect(upcoming.map(&:text)).to eq(["Yesterday", "Water the plants", "Today", "Call the dentist"])
      expect(response.parsed_body.css("#overdue-reminders")).to be_empty
    end

    context "when the user shows only today" do
      it "lists only today's reminders and earlier ones not yet overdue" do
        travel_to Time.zone.parse("2026-10-19 18:00")
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "today")
        create(:reminder, line: "Water the plants (@8pm)", remind_at: Time.zone.parse("2026-10-19 20:00"))
        create(:reminder, line: "Weed the garden (@yesterday 8pm)", remind_at: Time.zone.parse("2026-10-18 20:00"))
        create(:reminder, line: "Call the dentist (@tomorrow 9am)", remind_at: Time.zone.parse("2026-10-20 09:00"))

        get root_path

        expect(response.parsed_body.css("#upcoming-reminders li p.font-medium").map(&:text))
          .to eq(["Weed the garden", "Water the plants"])
        expect(response.parsed_body.css("#reminder-filter [aria-pressed=true]").text).to eq("Today")
      end
    end

    context "when nothing is left today" do
      it "shows that the day is done, without the hint about adding reminders" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "today")

        get root_path

        expect(response.parsed_body.at_css("#all-done").text).to include("All done for today")
        expect(response.parsed_body.at_css("#upcoming-reminders").text).to_not include("Add a reminder")
      end
    end

    context "when nothing is left today but something is overdue" do
      it "says nothing else is due today rather than that the day is done" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "today")
        create(:reminder, line: "Pay rent (@Oct 1)", remind_at: 3.days.ago)

        get root_path

        expect(response.parsed_body.at_css("#upcoming-reminders").text.strip).to eq("Nothing else today.")
        expect(response.parsed_body.at_css("#all-done")).to be_nil
      end
    end

    context "when the user shows all reminders and has none" do
      it "shows the hint about adding reminders" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "all")

        get root_path

        expect(response.parsed_body.at_css("#upcoming-reminders").text).to include("Add a reminder to any")
        expect(response.parsed_body.at_css("#all-done")).to be_nil
      end
    end

    it "lists reminders more than the user's overdue hours past as overdue, oldest first, with their dates" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      sign_in create(:user, note_folders: ["Tabitha"], overdue_after_hours: 6)
      create(:reminder, line: "Call the dentist (@9am)", remind_at: Time.zone.parse("2026-10-19 09:00"))
      create(:reminder, line: "Return library books (@Jan 5)", remind_at: Time.zone.parse("2026-01-05 08:00"))
      create(:reminder, line: "Get dry cleaning (@1pm)", remind_at: Time.zone.parse("2026-10-19 13:00"))

      get root_path

      overdue = response.parsed_body.css("#overdue-reminders li")
      expect(overdue.map { it.at_css("p.font-medium").text }).to eq(["Return library books", "Call the dentist"])
      expect(overdue.first.text).to include("Mon, Jan 5 at 8:00 AM")
      expect(response.parsed_body.css("#upcoming-reminders li p.font-medium").map(&:text)).to eq(["Get dry cleaning"])
    end

    it "lists the user's reminders whose time couldn't be understood" do
      sign_in create(:user, note_folders: ["Tabitha"])
      create(:reminder, note_path: "Tabitha/Garden.md", line: "Water the plants (@whenever)", directive: "whenever",
        remind_at: nil)

      get root_path

      expect(response.parsed_body.css("#unscheduled-reminders").text).to include("Couldn't understand “whenever”")
    end

    context "when the user shows what's done" do
      it "lists what they marked done grouped by day, most recent first" do
        travel_to Time.zone.parse("2026-10-19 18:00")
        user = sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "done")
        create(:reminder_completion, user:, text: "Renew passport", created_at: Time.zone.parse("2026-10-01 10:00"))
        create(:reminder_completion, user:, text: "Call the dentist", created_at: Time.zone.parse("2026-10-19 14:30"))
        create(:reminder_completion, user:, text: "Pay rent", created_at: Time.zone.parse("2026-10-16 09:00"))
        create(:reminder_completion, user:, text: "Weed the garden", created_at: Time.zone.parse("2026-10-18 20:00"))

        get root_path

        done = response.parsed_body.css("#upcoming-reminders h2, #upcoming-reminders li p.font-medium").map(&:text)
        expect(done).to eq(["Today", "Call the dentist", "Yesterday", "Weed the garden", "Fri, Oct 16", "Pay rent",
                            "Thu, Oct 1", "Renew passport"])
      end

      it "shows when each was done, leaving out other users' and those more than 30 days ago" do
        travel_to Time.zone.parse("2026-10-19 18:00")
        user = sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "done")
        create(:reminder_completion, user:, text: "Call the dentist", created_at: Time.zone.parse("2026-10-19 14:30"))
        create(:reminder_completion, user:, text: "Mow the lawn", created_at: Time.zone.parse("2026-09-19 17:59"))
        create(:reminder_completion, text: "Change the oil", created_at: Time.zone.parse("2026-10-19 12:00"))

        get root_path

        expect(response.parsed_body.css("#upcoming-reminders li").map { it.text.squish })
          .to eq(["Call the dentist 2:30 PM · in Errands"])
      end

      it "says when nothing has been marked done" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "done")

        get root_path

        expect(response.parsed_body.at_css("#upcoming-reminders").text.strip)
          .to eq("Nothing marked done in the last 30 days.")
        expect(response.parsed_body.css("#reminder-filter [aria-pressed=true]").text).to eq("Done")
      end

      it "searches the reminders still to do" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "done")
        create(:reminder, line: "Call the dentist (@tomorrow 9am)", remind_at: 1.day.from_now)

        get root_path(q: "dentist")

        expect(response.parsed_body.css("#upcoming-reminders li p.font-medium").map(&:text)).to eq(["Call the dentist"])
      end
    end

    context "when searching" do
      it "lists the reminders whose text or notes match, even ones after today when showing only today" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "today")
        create(:reminder, line: "Call the dentist (@tomorrow 9am)", remind_at: 1.day.from_now)
        create(:reminder, line: "Pick up dry cleaning (@monday)", remind_at: 3.days.from_now, notes: "Ask the dentist")
        create(:reminder, line: "Water the plants (@8pm)", remind_at: 1.hour.from_now)

        get root_path(q: "Dentist")

        expect(response.parsed_body.css("#upcoming-reminders li p.font-medium").map(&:text))
          .to eq(["Call the dentist", "Pick up dry cleaning"])
        expect(response.parsed_body.at_css("#reminder-search input")["value"]).to eq("Dentist")
      end

      it "narrows overdue reminders and ones that need a clearer time too" do
        sign_in create(:user, note_folders: ["Tabitha"])
        create(:reminder, line: "Pay rent (@Oct 1)", remind_at: 3.days.ago)
        create(:reminder, line: "Renew the passport (@Oct 1)", remind_at: 3.days.ago)
        create(:reminder, line: "Pay the plumber (@someday)", directive: "someday", remind_at: nil)
        create(:reminder, line: "Call the plumber (@someday)", directive: "someday", remind_at: nil)

        get root_path(q: "pay")

        expect(response.parsed_body.css("#overdue-reminders li p.font-medium").map(&:text)).to eq(["Pay rent"])
        expect(response.parsed_body.at_css("#upcoming-reminders").text).to_not include("No reminders match")
        expect(response.parsed_body.css("#unscheduled-reminders li p.font-medium").map(&:text))
          .to eq(["Pay the plumber"])
      end

      it "says when nothing matches" do
        sign_in create(:user, note_folders: ["Tabitha"], reminder_filter: "today")

        get root_path(q: "dentist")

        expect(response.parsed_body.at_css("#upcoming-reminders").text.strip).to eq("No reminders match “dentist”.")
      end
    end

    context "when the user hasn't chosen any folders" do
      it "asks them to choose folders" do
        sign_in create(:user, note_folders: [])

        get root_path

        expect(response.parsed_body.css("#no-folders a").first["href"]).to eq(settings_path(anchor: "folders"))
      end
    end
  end

  describe "GET /reminders.json" do
    it "returns the user's overdue hours and scheduled reminders, soonest first" do
      user = create(:user, note_folders: ["Tabitha"], overdue_after_hours: 6)
      create(:reminder, line: "- [ ] Renew passport (@Dec 1)", remind_at: Time.zone.parse("2026-12-01 09:00"))
      create(:reminder, line: "- [ ] Take vitamins (@every day at 8am)", directive: "every day at 8am",
        remind_at: Time.zone.parse("2026-10-20 08:00"), heading: "Health", notes: "With breakfast")
      create(:reminder, line: "Water the plants (@whenever)", directive: "whenever", remind_at: nil)

      get reminders_path(format: :json), headers: { "Authorization" => "Bearer #{user.api_token}" }

      expect(response.parsed_body["overdue_after_hours"]).to eq(6)
      expect(response.parsed_body["reminders"].pluck("text")).to eq(["Take vitamins", "Renew passport"])
      expect(response.parsed_body["reminders"].first).to include("remind_at" => "2026-10-20T08:00:00.000-06:00",
        "recurring" => true, "note_path" => "Tabitha/Errands.md", "heading" => "Health", "notes" => "With breakfast")
    end
  end

  describe "POST /reminders" do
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

    it "adds the reminder to the end of the user's note and lists it at once" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      sign_in create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")

      post reminders_path, params: { reminder_addition: { text: " Call the  dentist ", time: "tomorrow 9am" } }
      follow_redirect!

      block_id = Reminder.sole.block_id
      expect(block_id).to match(/\A[A-Z0-9]{4}\z/)
      expect(inbox.read).to eq("- [ ] Call the dentist (@tomorrow 9am) ^#{block_id}\n")
      expect(Reminder.sole).to have_attributes(note_path: "Tabitha/Inbox.md", directive: "tomorrow 9am",
        remind_at: Time.zone.parse("2026-10-20 09:00"))
      expect(response.parsed_body.css("#upcoming-reminders li p.font-medium").map(&:text)).to eq(["Call the dentist"])
    end

    context "when the reminder repeats until a relative date" do
      it "stores the date it ends on" do
        travel_to Time.zone.parse("2026-10-19 18:00")
        sign_in create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")

        post reminders_path, params: { reminder_addition: { text: "Floss", time: "every day until friday" } }

        expect(Reminder.sole).to have_attributes(remind_at: Time.zone.parse("2026-10-20 09:00"),
          starts_on: Date.new(2026, 10, 20), ends_on: Date.new(2026, 10, 23))
      end
    end

    context "when the time isn't understood" do
      it "shows the error and adds nothing" do
        sign_in create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")

        post reminders_path, params: { reminder_addition: { text: "Call the dentist", time: "whenever" } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.at_css("#new-reminder")["hidden"]).to be_nil
        expect(response.parsed_body.at_css("#new-reminder").text)
          .to include("Needs a clearer time. Couldn't understand “whenever”.")
        expect(inbox).to_not exist
        expect(Reminder.count).to eq(0)
      end
    end

    context "when requesting JSON" do
      it "returns the new reminder" do
        user = create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")

        post reminders_path(format: :json), params: { reminder_addition: { text: "Call the dentist", time: "friday" } },
          headers: { "Authorization" => "Bearer #{user.api_token}" }

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include("id" => Reminder.sole.id, "text" => "Call the dentist")
      end
    end

    context "when requesting JSON for a user who hasn't chosen a note for new reminders" do
      it "returns the error and adds nothing" do
        user = create(:user, note_folders: ["Tabitha"])

        post reminders_path(format: :json), params: { reminder_addition: { text: "Call the dentist", time: "friday" } },
          headers: { "Authorization" => "Bearer #{user.api_token}" }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to eq(["Choose a note for new reminders in Settings first"])
        expect(Reminder.count).to eq(0)
      end
    end
  end
end
