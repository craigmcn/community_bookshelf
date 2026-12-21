require "test_helper"

class Handbook::MarkdownTest < ActiveSupport::TestCase
  def html(text) = Handbook::Markdown.to_html(text)

  test "paragraphs, with inline formatting" do
    assert_equal "<p>Choose <strong>Sign In</strong>, <em>then</em> type <code>me@example.com</code>.</p>\n<p>Next.</p>",
      html("Choose **Sign In**, *then* type `me@example.com`.\n\nNext.")
  end

  test "lines in one paragraph join with spaces" do
    assert_equal "<p>One two</p>", html("One\ntwo")
  end

  test "bullet and numbered lists" do
    assert_equal "<ul><li>One</li><li><strong>Two</strong></li></ul>", html("- One\n- **Two**")
    assert_equal "<ol><li>First</li><li>Second</li></ol>", html("1. First\n2. Second")
  end

  test "HTML is escaped, and code keeps its contents literal" do
    assert_equal "<p>Not a &lt;script&gt; <code>**not bold**</code></p>", html("Not a <script> `**not bold**`")
  end

  test "links to web pages and app paths, but not javascript: URLs" do
    assert_equal %(<p>See <a href="/admin/readings">the queue</a>.</p>), html("See [the queue](/admin/readings).")
    assert_raises(Handbook::Markdown::Unsupported) { html("[x](javascript:alert(1))") }
  end

  test "extra blank lines don't make empty blocks" do
    assert_equal "<p>a</p>\n<p>b</p>", html("a\n\n\n\nb")
  end

  test "a link's URL is kept as written, and its label can be bold" do
    assert_equal %(<p><a href="/a*b*c">see <strong>this</strong></a></p>), html("[see **this**](/a*b*c)")
  end

  test "protocol-relative URLs are refused, since they leave the site" do
    assert_raises(Handbook::Markdown::Unsupported) { html("[x](//evil.example)") }
    assert_raises(Handbook::Markdown::Unsupported) { html("[x](/\\evil.example)") }
  end

  test "anything outside the subset raises rather than importing as stray symbols" do
    ["# Heading", "> quote", "| a | b |", "```\ncode\n```", "<div>raw</div>", "Intro\n- item"].each do |text|
      assert_raises(Handbook::Markdown::Unsupported, text) { html(text) }
    end
  end
end
