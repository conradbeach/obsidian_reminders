# Something on a line of a note in the vault, with its note_path, heading and any block_id, that opens there in
# Obsidian.
module Reminder::Linkable
  def note_name
    File.basename(note_path, ".md")
  end

  # Opens the note at the block, or its heading until it has a block ID; Obsidian can't open a line number.
  def obsidian_url
    file = [note_path.delete_suffix(".md"), block_id ? "^#{block_id}" : heading].compact.join("#")
    "obsidian://open?vault=#{ERB::Util.url_encode(Rails.configuration.x.vault_name)}&file=#{ERB::Util.url_encode(file)}"
  end
end
