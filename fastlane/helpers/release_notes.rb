# Converts semantic-release's markdown notes into plain text for the App Store
# "What's New" field (no markdown, max 4000 characters).
module ReleaseNotes
  MAX_LENGTH = 4000
  FALLBACK = "Bug fixes and improvements.".freeze

  def self.plain_text(markdown)
    text = markdown.to_s.lines.reject { |line| line.start_with?("# ", "## ") }.join
    text = text
           .gsub(/\s*\(\[[0-9a-f]{7,40}\]\([^)]*\)\)/, "") # commit links
           .gsub(/,?\s*closes \[#\d+\]\([^)]*\)/i, "")      # issue references
           .gsub(/\[([^\]]+)\]\([^)]*\)/, '\1')             # remaining links → text
           .gsub(/^#+\s*(.+)$/, '\1:')                      # headings
           .gsub(/\*\*([^*]+)\*\*/, '\1')                   # bold scopes
           .gsub(/^[*-] /, "• ")
           .gsub(/\n{3,}/, "\n\n")
           .strip
    text = FALLBACK if text.empty?
    text[0, MAX_LENGTH]
  end
end
