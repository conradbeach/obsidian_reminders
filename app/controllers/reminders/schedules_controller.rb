class Reminders::SchedulesController < ApplicationController
  def update
    reminder = Current.user.reminders.find(params.expect(:reminder_id))
    rescheduling = Reminder::Rescheduling.new(reminder:, time: params.expect(:time))

    if rescheduling.save
      redirect_to root_path
    else
      render_errors(reminder, rescheduling.errors)
    end
  end

  private

  # In the reminder's row, kept as the list refreshes until the field is closed or the reminder is rescheduled.
  def render_errors(reminder, errors)
    message = helpers.tag.p(errors.full_messages.to_sentence, data: { morph_keep: true })
    render turbo_stream: turbo_stream.update(helpers.dom_id(reminder, :schedule_errors), html: message),
      status: :unprocessable_content
  end
end
