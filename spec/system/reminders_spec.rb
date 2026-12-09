require "rails_helper"

RSpec.describe "Reminders" do
  it "shows upcoming reminders after signing in" do
    user = create(:user, note_folders: ["Tabitha"])
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Call the dentist (@tomorrow 9am)")

    visit root_path
    expect(page).to have_current_path(new_session_path)
    sign_in_as(user)

    within("#upcoming-reminders") do
      expect(page).to have_content("Call the dentist")
      expect(page).to have_link("Errands", href: "obsidian://open?vault=Vault&file=Tabitha%2FErrands")
    end
  end

  it "refreshes the list when the app comes back on screen" do
    user = create(:user, note_folders: ["Tabitha"])
    visit root_path
    sign_in_as(user)
    expect(page).to have_content("Nothing coming up")

    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

    expect(page).to have_content("Pick up dry cleaning")
  end

  it "hides a reminder as soon as it's marked done" do
    user = create(:user, note_folders: ["Tabitha"])
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    visit root_path
    sign_in_as(user)

    click_on "Mark “Pick up dry cleaning” done"

    expect(page).to have_content("Nothing coming up")
  end

  it "puts back a reminder marked done when Undo is tapped" do
    user = create(:user, note_folders: ["Tabitha"])
    reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    visit root_path
    sign_in_as(user)

    click_on "Mark “Pick up dry cleaning” done"
    expect(page).to have_content("Nothing coming up")
    within("#completion-undo") do
      expect(page).to have_content("Done: Pick up dry cleaning")
      click_on "Undo"
    end

    expect(page).to have_css("#upcoming-reminders", text: "Pick up dry cleaning")
    expect(page).to have_no_css("#completion-undo")
    expect(reminder.reload.completed_at).to be_nil
  end

  it "lists a reminder marked done under Done" do
    user = create(:user, note_folders: ["Tabitha"])
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    visit root_path
    sign_in_as(user)

    click_on "Mark “Pick up dry cleaning” done"
    expect(page).to have_content("Nothing coming up")
    click_on "Done"

    within("#upcoming-reminders") do
      expect(page).to have_content("Today")
      expect(page).to have_content("Pick up dry cleaning")
    end
  end

  it "searches as you type, keeps the results as the list refreshes, and shows everything again once closed" do
    user = create(:user, note_folders: ["Tabitha"])
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Call the dentist (@friday)")
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    visit root_path
    sign_in_as(user)
    expect(page).to have_no_field("Search")

    click_on "Search reminders"
    fill_in "Search", with: "dent"
    expect(page).to have_no_content("Pick up dry cleaning")
    expect(page).to have_content("Call the dentist")

    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Ask the dentist about the crown (@friday)")
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_content("Ask the dentist about the crown")
    expect(page).to have_no_content("Pick up dry cleaning")
    expect(page).to have_field("Search", with: "dent")

    click_on "Search reminders"
    expect(page).to have_content("Pick up dry cleaning")
    expect(page).to have_no_field("Search")
  end

  it "shows a reminder's notes when tapped, and keeps them open as the list refreshes" do
    user = create(:user, note_folders: ["Tabitha"])
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Call the dentist (@friday)",
      notes: "Ask about the crown")
    visit root_path
    sign_in_as(user)
    expect(page).to have_no_content("Ask about the crown")

    find("summary", text: "Call the dentist").click
    expect(page).to have_content("Ask about the crown")

    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_content("Pick up dry cleaning")
    expect(page).to have_content("Ask about the crown")
  end

  it "opens the new reminder form from the + button, keeps what's typed as the list refreshes, and closes once added" do
    user = create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")
    visit root_path
    sign_in_as(user)
    expect(page).to have_no_field("Reminder")

    click_on "New reminder"
    fill_in "Reminder", with: "Call the dentist"
    create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_content("Pick up dry cleaning")
    expect(page).to have_field("Reminder", with: "Call the dentist")

    original_path = Rails.configuration.x.vault_path
    Dir.mktmpdir do |dir|
      Rails.configuration.x.vault_path = dir
      fill_in "When", with: "tomorrow 9am"
      click_on "Add"

      expect(page).to have_css("#upcoming-reminders", text: "Call the dentist")
      expect(page).to have_no_field("Reminder")
      click_on "New reminder"
      expect(page).to have_field("Reminder", with: "")
    ensure
      Rails.configuration.x.vault_path = original_path
    end
  end

  it "keeps an error and what was typed as the list refreshes, and clears both once a reminder is added" do
    user = create(:user, note_folders: ["Tabitha"], reminders_note: "Tabitha/Inbox.md")
    visit root_path
    sign_in_as(user)
    original_path = Rails.configuration.x.vault_path

    Dir.mktmpdir do |dir|
      Rails.configuration.x.vault_path = dir
      click_on "New reminder"
      fill_in "Reminder", with: "Call the dentist"
      fill_in "When", with: "someday"
      click_on "Add"
      expect(page).to have_content("Needs a clearer time. Couldn't understand “someday”.")

      create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@friday)")
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to have_content("Pick up dry cleaning")
      expect(page).to have_content("Couldn't understand “someday”")
      expect(page).to have_field("Reminder", with: "Call the dentist")
      expect(page).to have_field("When", with: "someday")

      fill_in "When", with: "tomorrow 9am"
      click_on "Add"
      expect(page).to have_css("#upcoming-reminders", text: "Call the dentist")
      click_on "New reminder"
      expect(page).to have_field("Reminder", with: "")
      expect(page).to have_field("When", with: "")
      expect(page).to have_no_content("Couldn't understand")
    ensure
      Rails.configuration.x.vault_path = original_path
    end
  end

  it "reschedules a reminder swiped to the left, showing an error until its new time is understood" do
    # Monday evening.
    travel_to Time.zone.parse("2026-10-19 18:00")
    user = create(:user, note_folders: ["Tabitha"])
    original_path = Rails.configuration.x.vault_path

    Dir.mktmpdir do |dir|
      Rails.configuration.x.vault_path = dir
      Pathname(dir).join("Tabitha").mkpath
      Pathname(dir).join("Tabitha/Errands.md").write("- [ ] Pick up dry cleaning (@tomorrow 9am)\n")
      reminder = create(:reminder, note_path: "Tabitha/Errands.md", line: "- [ ] Pick up dry cleaning (@tomorrow 9am)")
      visit root_path
      sign_in_as(user)
      expect(page).to have_no_field("When", with: "tomorrow 9am")

      swipe_left("Pick up dry cleaning")
      expect(page).to have_field("When", with: "tomorrow 9am", focused: true)
      expect(page).to have_css("[data-reschedule-target=track]") { |track|
        track.evaluate_script("this.scrollLeft").zero?
      }
      fill_in "When", with: "someday"
      click_on "Save"
      expect(page).to have_content("Needs a clearer time. Couldn't understand “someday”.")

      fill_in "When", with: "thursday 3pm"
      click_on "Save"

      within("#upcoming-reminders") do
        expect(page).to have_content("Thursday")
        expect(page).to have_content("3:00 PM")
      end
      expect(page).to have_no_field("When", with: "thursday 3pm")
      expect(page).to have_no_content("Couldn't understand")
      expect(reminder.reload.directive).to eq("thursday 3pm")
    ensure
      Rails.configuration.x.vault_path = original_path
    end
  end

  it "doesn't open the When field of a repeating reminder marked done" do
    user = create(:user, note_folders: ["Tabitha"])
    create(:reminder, note_path: "Tabitha/Health.md", line: "- [ ] Floss (@every day 9pm)", directive: "every day 9pm",
      starts_on: Date.current)
    visit root_path
    sign_in_as(user)

    click_on "Mark “Floss” done"

    within("#completion-undo") { expect(page).to have_content("Done: Floss") }
    expect(page).to have_css("#upcoming-reminders", text: "Floss")
    expect(page).to have_no_field("When")
  end

  # A finger dragging the reminder's row most of the way to the left and letting go.
  def swipe_left(text)
    row = find("#upcoming-reminders li", text:)
    page.driver.with_playwright_page do |playwright_page|
      box = row.native.bounding_box
      x = box["x"] + (box["width"] * 0.9)
      y = box["y"] + 20
      session = playwright_page.context.new_cdp_session(playwright_page)
      touch = lambda { |type, *points|
        session.send_message("Input.dispatchTouchEvent", params: { type:, touchPoints: points })
      }

      touch.call("touchStart", { x:, y: })
      12.times do |step|
        touch.call("touchMove", { x: x - ((step + 1) * box["width"] * 0.06), y: })
        sleep 0.016
      end
      touch.call("touchEnd")
    end
  end
end
