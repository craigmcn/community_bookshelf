require "test_helper"

class Handbook::ImporterTest < ActiveSupport::TestCase
  # Not under test/fixtures: the host suite loads every YAML file there as a fixture
  DIR = File.expand_path("help_files", __dir__)

  def import(dir = DIR, **) = Handbook::Importer.new(dir, **).call

  test "creates sections, pages and entries in file order, with Markdown bodies" do
    importer = import

    basics = Handbook::Section.find_by!(title: "Basics")
    assert_equal ["Signing in", "For moderators"], basics.pages.map(&:title)
    assert_equal %w[moderator], basics.pages.last.roles
    assert_equal %w[member], Handbook::Section.find_by!(title: "More").roles
    entry = basics.pages.first.entries.sole
    assert_includes entry.body.to_s, "<strong>Sign In</strong>"
    assert_includes entry.body.to_s, "<li>Two</li>"
    assert_equal "Choose Sign In, then enter your email.\n\n• One\n• Two", entry.search_text
    assert_equal({created: 7}, importer.counts.to_h.transform_keys(&:to_sym))
  end

  test "running it again changes nothing" do
    import
    importer = nil

    assert_no_difference ["Handbook::Section.count", "Handbook::Page.count", "Handbook::Entry.count", "ActionText::RichText.count"] do
      importer = import
    end
    assert_equal({unchanged: 7}, importer.counts.to_h.transform_keys(&:to_sym))
  end

  test "a record edited in the app is left alone and reported, unless overwrite is set" do
    import
    entry = Handbook::Entry.find_by!(title: "How to sign in")
    entry.update!(body: "<p>Edited in the app.</p>")

    importer = import
    assert_equal ["Basics > Signing in > How to sign in"], importer.differences
    assert_includes entry.reload.body.to_s, "Edited in the app."

    assert_equal 1, import(overwrite: true).counts[:updated]
    assert_includes entry.reload.body.to_s, "<strong>Sign In</strong>"
  end

  test "an existing record is matched by title, so the fixtures' sections gain pages rather than repeat" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "a.yml"), {"title" => "Getting started", "pages" => [{"title" => "Lists"}]}.to_yaml)

      assert_no_difference "Handbook::Section.count" do
        import(dir)
      end
      assert_equal "Lists", handbook_sections(:getting_started).pages.reload.last.title
    end
  end

  test "a bad file names itself and imports nothing" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "01.yml"), {"title" => "Fine"}.to_yaml)
      File.write(File.join(dir, "02.yml"), {"title" => "Bad", "role" => ["admin"]}.to_yaml)

      error = assert_raises(Handbook::Importer::InvalidFile) { import(dir) }
      assert_match(/02\.yml: unknown section keys role/, error.message)
      assert_not Handbook::Section.exists?(title: "Fine")
    end
  end

  test "unsupported Markdown names the entry" do
    Dir.mktmpdir do |dir|
      entries = [{"title" => "Headed", "body" => "# Heading"}]
      File.write(File.join(dir, "01.yml"), {"title" => "S", "pages" => [{"title" => "P", "entries" => entries}]}.to_yaml)

      error = assert_raises(Handbook::Importer::InvalidFile) { import(dir) }
      assert_match(/Headed: Unsupported Markdown/, error.message)
    end
  end

  test "an unknown role fails like it does in the editor" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "01.yml"), {"title" => "S", "roles" => ["admim"]}.to_yaml)

      assert_raises(ActiveRecord::RecordInvalid) { import(dir) }
    end
  end

  test "an empty directory is an error, not a silent no-op" do
    Dir.mktmpdir { |dir| assert_raises(Handbook::Importer::InvalidFile) { import(dir) } }
  end
end
