require "erb"

module Handbook
  # The Markdown subset imported entry bodies use: paragraphs, "-" and "1." lists, **bold**,
  # *italic*, `code` and [links](url). Other block syntax raises; other inline syntax stays text.
  module Markdown
    class Unsupported < StandardError; end

    UNSUPPORTED_LINE = /\A(\#|>|\||```|~~~|<)/
    BULLET = /\A[-*] /
    NUMBERED = /\A\d+\. /
    LINK = /\[([^\]]+)\]\(([^)\s]+)\)/
    # A backslash is refused too, since browsers read /\host as //host
    SAFE_URL = %r{\A(https?://|mailto:|/(?!/)|#)}

    module_function

    def to_html(text)
      blocks = text.to_s.strip.split(/\n[ \t]*\n/).reject { it.strip.empty? }
      blocks.map { block(it.lines.map(&:strip)) }.join("\n")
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

    # Code spans and links are set aside first, so their contents (a * in a URL) aren't read as
    # emphasis; a link's label still gets emphasis of its own.
    def inline(text)
      held = []
      hold = ->(html) { held << html and "\u0000#{held.size - 1}\u0000" }
      html = ERB::Util.html_escape(text).gsub(/`([^`]+)`/) { hold.call("<code>#{$1}</code>") }
      html = html.gsub(LINK) do
        label, url = $1, $2
        raise Unsupported, "Links must be http(s), mailto, or a path, not #{url.inspect} (in [#{label}])" unless url.match?(SAFE_URL) && !url.include?("\\")

        hold.call(%(<a href="#{url}">#{emphasis(label)}</a>))
      end
      emphasis(html).gsub(/\u0000(\d+)\u0000/) { held[$1.to_i] }
    end

    def emphasis(html) = html.gsub(/\*\*(.+?)\*\*/, '<strong>\1</strong>').gsub(/\*(.+?)\*/, '<em>\1</em>')
  end
end
