FactoryBot.define do
  factory :reminder_completion, class: "Reminder::Completion" do
    user
    sequence(:reminder_id)
    text { "Call the dentist" }
    note_path { "Tabitha/Errands.md" }
  end
end
