require "erb"

module Handbook
  # The Markdown subset imported entry bodies use: paragraphs, "-" and "1." lists, **bold**,
  # *italic*, `code` and [links](url). Anything else raises, so it can't import as stray symbols.
  module Markdown
    class Unsupported < StandardError; end

    UNSUPPORTED_LINE = /\A(\#|>|\||```|~~~|<)/
    BULLET = /\A[-*] /
    NUMBERED = /\A\d+\. /
    LINK = /\[([^\]]+)\]\(([^)\s]+)\)/
    SAFE_URL = %r{\A(https?://|mailto:|/|#)}

    module_function

    def to_html(text)
      text.to_s.strip.split(/\n[ \t]*\n/).map { block(it.lines.map(&:strip)) }.join("\n")
    end

    def block(lines)
      if (line = lines.find { it.match?(UNSUPPORTED_LINE) })
        raise Unsupported, "Unsupported Markdown: #{line.inspect}"
      end

      if lines.all? { it.match?(BULLET) }
        list("ul", lines, BULLET)
      elsif lines.all? { it.match?(NUMBERED) }
        list("ol", lines, NUMBERED)
      elsif lines.any? { it.match?(BULLET) || it.match?(NUMBERED) }
        raise Unsupported, "A list item must fit on one line, with a blank line around the list: #{lines.first.inspect}"
      else
        "<p>#{inline(lines.join(" "))}</p>"
      end
    end

    def list(tag, lines, marker)
      "<#{tag}>#{lines.map { "<li>#{inline(it.sub(marker, ""))}</li>" }.join}</#{tag}>"
    end

    # Code spans go first and are set aside, so their contents aren't read as bold or links
    def inline(text)
      codes = []
      html = ERB::Util.html_escape(text).gsub(/`([^`]+)`/) do
        codes << "<code>#{$1}</code>"
        "\u0000#{codes.size - 1}\u0000"
      end
      html = html.gsub(LINK) do
        label, url = $1, $2
        raise Unsupported, "Links must be http(s), mailto, or a path: #{url}" unless url.match?(SAFE_URL)

        %(<a href="#{url}">#{label}</a>)
      end
      html = html.gsub(/\*\*(.+?)\*\*/, '<strong>\1</strong>').gsub(/\*(.+?)\*/, '<em>\1</em>')
      html.gsub(/\u0000(\d+)\u0000/) { codes[$1.to_i] }
    end
  end
end
