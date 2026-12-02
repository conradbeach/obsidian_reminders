# Marking a reminder done, which can be undone for a few seconds, and recording that the user did it.
module Reminder::Completable
  extend ActiveSupport::Concern

  # How long marking a reminder done can be undone. Its note isn't checked off until then.
  UNDO_PERIOD = 10.seconds

  included do
    # Kept after the reminder is deleted.
    has_many :completions, dependent: nil
  end

  # A repeating reminder moves on to its next occurrence, to be notified about again. Any other reminder, or a
  # repeating one past its last occurrence, is hidden at once and checked off in its note in the background, since
  # that waits on the sync and on the undo period.
  def complete(by:)
    transaction do
      completions.create!(user: by, text:, note_path:, heading:, block_id:)
      move_on_or_finish(undoable_until: UNDO_PERIOD.from_now, undo_remind_at: remind_at, undo_notified_at: notified_at)
    end
  end

  # Puts back a reminder marked done within the undo period, and takes it off the list of what's done. False once
  # it's over.
  def undo_completion
    return false unless undoable_until&.future?

    transaction do
      completions.order(:created_at).last.destroy!
      update!(remind_at: undo_remind_at, notified_at: undo_notified_at, completed_at: nil, undoable_until: nil)
    end
  end

  private

  def move_on_or_finish(**undo)
    if (next_time = next_occurrence)
      update!(remind_at: next_time, notified_at: nil, **undo)
    else
      update!(completed_at: Time.current, **undo)
      CheckOffReminderJob.set(wait_until: undoable_until).perform_later(self)
    end
  end

  def next_occurrence
    next_time = recurrence&.next_time(occurrence: remind_at, done_at: Time.current)
    next_time if next_time && (!ends_on || next_time.to_date <= ends_on)
  end
end
