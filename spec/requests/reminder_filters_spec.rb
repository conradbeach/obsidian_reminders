require "rails_helper"

RSpec.describe "Reminder filters" do
  describe "PATCH /reminder_filter" do
    it "remembers which reminders the user shows" do
      user = sign_in create(:user)

      patch reminder_filter_path, params: { reminder_filter: "done" }
      expect(response).to redirect_to(root_path)
      expect(user.reload.reminder_filter).to eq("done")

      patch reminder_filter_path, params: { reminder_filter: "today" }
      expect(user.reload.reminder_filter).to eq("today")
    end
  end
end
