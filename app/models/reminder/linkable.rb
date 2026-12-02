# Something in a note of the vault, at its note_path and under its heading, that opens there in Obsidian.
module Reminder::Linkable
  def note_name
    File.basename(note_path, ".md")
  end

  # Opens the note at the heading, since Obsidian can't open a note at a line.
  def obsidian_url
    file = [note_path.delete_suffix(".md"), heading].compact.join("#")
    "obsidian://open?vault=#{ERB::Util.url_encode(Rails.configuration.x.vault_name)}&file=#{ERB::Util.url_encode(file)}"
  end
end
