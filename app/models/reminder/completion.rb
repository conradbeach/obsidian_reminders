# A reminder a user marked done, or one occurrence of a repeating one, listed under Done from when it was created. It
# keeps the reminder's text and where it was, since a reminder is deleted soon after its line is checked off.
class Reminder::Completion < ApplicationRecord
  include Reminder::Linkable

  # Completions are listed, and kept, for this long.
  KEPT_FOR = 30.days

  belongs_to :user

  scope :recent, -> { where(created_at: KEPT_FOR.ago..).order(created_at: :desc) }

  def self.delete_old
    where(created_at: ...KEPT_FOR.ago).delete_all
  end
end
