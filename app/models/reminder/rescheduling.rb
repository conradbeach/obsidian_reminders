# A new time for a reminder, given in the app: its directive is replaced in its note ("(@friday)" becomes
# "(@monday 3pm)") and it's scheduled again from now, as if it had been edited in Obsidian.
class Reminder::Rescheduling
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :time, :string
  attr_accessor :reminder

  validates :time, presence: true
  validate :time_understood, if: -> { time.present? }

  # Whether the reminder was rescheduled.
  def save
    return false unless valid?
    return true if reminder.reschedule_in_vault(directive)

    errors.add(:base, "This reminder just changed in its note. Try again in a moment.")
    false
  rescue Vault::Busy
    errors.add(:base, "The vault is busy syncing. Try again in a moment.")
    false
  end

  private

  def directive
    time.squish
  end

  def time_understood
    return if Reminder::Directive.new(directive).time

    # Worded like the list of reminders whose time couldn't be understood.
    errors.add(:base, "Needs a clearer time. Couldn't understand “#{directive}”.")
  end
end
