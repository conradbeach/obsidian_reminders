require "rails_helper"

RSpec.describe Reminder::Completion do
  describe ".delete_old" do
    it "deletes completions more than 30 days old and keeps newer ones" do
      travel_to Time.zone.parse("2026-10-19 18:00")
      old = create(:reminder_completion, created_at: Time.zone.parse("2026-09-19 17:59"))
      recent = create(:reminder_completion, created_at: Time.zone.parse("2026-09-19 18:01"))

      described_class.delete_old

      expect(described_class).to_not exist(old.id)
      expect(described_class).to exist(recent.id)
    end
  end
end
