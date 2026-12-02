class ReminderFiltersController < ApplicationController
  def update
    Current.user.update!(reminder_filter: params.expect(:reminder_filter))
    redirect_to root_path
  end
end
