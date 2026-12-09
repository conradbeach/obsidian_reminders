require "rails_helper"

RSpec.describe "Reminder schedules" do
  describe "PATCH /reminders/:id/schedule" do
    around do |example|
      Dir.mktmpdir do |dir|
        original_path = Rails.configuration.x.vault_path
        Rails.configuration.x.vault_path = dir
        example.run
      ensure
        Rails.configuration.x.vault_path = original_path
      end
    end

    let(:note) { Pathname(Rails.configuration.x.vault_path).join("Tabitha/Errands.md").tap { it.dirname.mkpath } }

    it "replaces the directive in the note and schedules the reminder again from now, to be sent again" do
      # Monday evening.
      travel_to Time.zone.parse("2026-10-19 18:00")
      sign_in create(:user, note_folders: ["Tabitha"])
      note.write("- [ ] Call the dentist (@friday) ^K3P9\n")
      reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Call the dentist (@friday) ^K3P9",
        directive: "friday", block_id: "K3P9", remind_at: Time.zone.parse("2026-10-16 09:00"), notified_at: 3.days.ago)

      patch reminder_schedule_path(reminder), params: { time: " thursday  3pm " }

      expect(response).to redirect_to(root_path)
      expect(note.read).to eq("- [ ] Call the dentist (@thursday 3pm) ^K3P9\n")
      expect(reminder.reload).to have_attributes(line: "- [ ] Call the dentist (@thursday 3pm) ^K3P9",
        directive: "thursday 3pm", remind_at: Time.zone.parse("2026-10-22 15:00"), notified_at: nil)
    end

    it "keeps the time it was given when the vault is next scanned" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      sign_in create(:user, note_folders: ["Tabitha"])
      note.write("Call the dentist (@friday)\n")
      reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "Call the dentist (@friday)",
        directive: "friday", remind_at: Time.zone.parse("2026-10-23 09:00"))

      patch reminder_schedule_path(reminder), params: { time: "tomorrow 8am" }
      travel 1.day
      Reminder.sync(Vault.synced)

      expect(Reminder.sole).to have_attributes(id: reminder.id, remind_at: Time.zone.parse("2026-10-20 08:00"))
    end

    context "when given the time it already has" do
      it "reads it again from now" do
        # Monday evening, for a reminder written last Thursday.
        travel_to Time.zone.parse("2026-10-19 18:00")
        sign_in create(:user, note_folders: ["Tabitha"])
        note.write("Call the dentist (@tomorrow 9am)\n")
        reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "Call the dentist (@tomorrow 9am)",
          directive: "tomorrow 9am", remind_at: Time.zone.parse("2026-10-16 09:00"))

        patch reminder_schedule_path(reminder), params: { time: "tomorrow 9am" }

        expect(reminder.reload.remind_at).to eq(Time.zone.parse("2026-10-20 09:00"))
      end
    end

    context "when the reminder repeats" do
      it "starts the new repeat from its first occurrence" do
        # Monday evening.
        travel_to Time.zone.parse("2026-10-19 18:00")
        sign_in create(:user, note_folders: ["Tabitha"])
        note.write("Floss (@every day 9pm)\n")
        reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "Floss (@every day 9pm)",
          directive: "every day 9pm", starts_on: Date.new(2026, 10, 1), remind_at: Time.zone.parse("2026-10-19 21:00"))

        patch reminder_schedule_path(reminder), params: { time: "every wednesday 7pm" }

        expect(reminder.reload).to have_attributes(remind_at: Time.zone.parse("2026-10-21 19:00"),
          starts_on: Date.new(2026, 10, 21))
      end
    end

    context "when the line has another reminder" do
      it "leaves the other's directive and time alone, and it's still recognized when the vault is next scanned" do
        sign_in create(:user, note_folders: ["Tabitha"])
        line = "Renew passport (@Nov 1) (@Dec 1)"
        note.write("#{line}\n")
        november = create(:reminder, note_path: "Tabitha/Errands.md", line:, directive: "Nov 1",
          remind_at: Time.zone.parse("2026-11-01 09:00"))
        december = create(:reminder, note_path: "Tabitha/Errands.md", line:, directive: "Dec 1")

        patch reminder_schedule_path(december), params: { time: "Dec 15" }
        Reminder.sync(Vault.synced)

        expect(november.reload).to have_attributes(line: "Renew passport (@Nov 1) (@Dec 15)", directive: "Nov 1",
          remind_at: Time.zone.parse("2026-11-01 09:00"), missing_since: nil)
      end
    end

    context "when the time isn't understood" do
      it "shows the error in the reminder's row and changes nothing" do
        sign_in create(:user, note_folders: ["Tabitha"])
        note.write("Call the dentist (@friday)\n")
        reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "Call the dentist (@friday)",
          directive: "friday")

        patch reminder_schedule_path(reminder), params: { time: "whenever" }, as: :turbo_stream

        expect(response).to have_http_status(:unprocessable_content)
        stream = Nokogiri::HTML5.fragment(response.body).at_css("turbo-stream[target='schedule_errors_reminder_#{reminder.id}']")
        expect(stream.at_css("template").inner_html).to include("Needs a clearer time. Couldn't understand “whenever”.")
        expect(note.read).to eq("Call the dentist (@friday)\n")
        expect(reminder.reload.directive).to eq("friday")
      end
    end

    context "when the line changed in the note since the last scan" do
      it "shows an error and changes nothing" do
        sign_in create(:user, note_folders: ["Tabitha"])
        note.write("Call the dentist (@saturday)\n")
        reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "Call the dentist (@friday)",
          directive: "friday")

        patch reminder_schedule_path(reminder), params: { time: "monday" }, as: :turbo_stream

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("This reminder just changed in its note. Try again in a moment.")
        expect(note.read).to eq("Call the dentist (@saturday)\n")
        expect(reminder.reload.directive).to eq("friday")
      end
    end

    it "doesn't reschedule another user's reminder" do
      sign_in create(:user, note_folders: ["Tabitha"])
      reminder = create(:reminder, note_path: "Conrad/Errands.md", line: "Change the oil (@friday)",
        directive: "friday")

      patch reminder_schedule_path(reminder), params: { time: "monday" }

      expect(response).to have_http_status(:not_found)
      expect(reminder.reload.directive).to eq("friday")
    end
  end
end
