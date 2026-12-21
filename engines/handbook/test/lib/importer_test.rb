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
    assert_includes importer.labels(:created), "Basics > For moderators > Moderating"
  end

  test "running it again changes nothing" do
    import
    importer = nil

    assert_no_difference ["Handbook::Section.count", "Handbook::Page.count", "Handbook::Entry.count", "ActionText::RichText.count"] do
      importer = import
    end
    assert_equal({unchanged: 7}, importer.counts.to_h.transform_keys(&:to_sym))
  end

  def write(dir, name, data) = File.write(File.join(dir, name), data.to_yaml)

  def section_file(body) = {"title" => "S", "pages" => [{"title" => "P", "entries" => [{"title" => "E", "body" => body}]}]}

  test "a change to the file reaches a record nobody edited in the app" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", section_file("Old"))
      import(dir)
      write(dir, "01.yml", section_file("New"))

      assert_equal ["S > P > E"], import(dir).labels(:updated)
      assert_includes Handbook::Entry.find_by!(title: "E").body.to_s, "New"
      assert_includes import(dir).labels(:unchanged), "S > P > E"
    end
  end

  test "a change to the file doesn't reach a record edited in the app" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", section_file("Old"))
      import(dir)
      Handbook::Entry.find_by!(title: "E").update!(body: "<p>Edited</p>")
      write(dir, "01.yml", section_file("New"))

      assert_equal ["S > P > E"], import(dir).differences
      assert_includes Handbook::Entry.find_by!(title: "E").body.to_s, "Edited"
    end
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

  test "help deleted in the app isn't recreated, nor are its pages and entries" do
    import
    Handbook::Section.find_by!(title: "Basics").destroy!
    Handbook::Page.find_by!(title: "Lists").destroy!

    importer = nil
    assert_no_difference ["Handbook::Section.count", "Handbook::Page.count", "Handbook::Entry.count"] do
      importer = import
    end
    assert_equal ["Basics", "More > Lists"], importer.labels(:deleted)
  end

  test "help renamed in the app still matches its file entry, so it isn't duplicated" do
    import
    Handbook::Page.find_by!(title: "Signing in").update!(title: "Signing in and out")

    importer = nil
    assert_no_difference "Handbook::Page.count" do
      importer = import
    end
    assert_equal ["Basics > Signing in"], importer.differences
    assert_equal 1, import(overwrite: true).counts[:updated]
    assert Handbook::Page.exists?(title: "Signing in")
  end

  test "an explicit key keeps the match when the file renames a record" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "01.yml")
      File.write(path, {"key" => "start", "title" => "Start here"}.to_yaml)
      import(dir)
      File.write(path, {"key" => "start", "title" => "Getting going"}.to_yaml)

      assert_no_difference "Handbook::Section.count" do
        assert_equal 1, import(dir, overwrite: true).counts[:updated]
      end
      assert Handbook::Section.exists?(title: "Getting going")
    end
  end

  test "records each import's key from the file's titles, so the next import finds the same records" do
    import
    assert_equal "basics/signing-in/how-to-sign-in", Handbook::Import.find_by!(record: Handbook::Entry.find_by!(title: "How to sign in")).key

    assert_includes import.labels(:unchanged), "Basics > Signing in > How to sign in"
  end

  test "a key repeated in one import fails rather than losing a record" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", {"title" => "S", "pages" => [{"title" => "Lists (shelves)"}, {"title" => "Lists shelves"}]})

      error = assert_raises(Handbook::Importer::InvalidFile) { import(dir) }
      assert_match(%r{duplicate key s/lists-shelves}, error.message)
    end
  end

  test "a title that makes no key, or isn't text, fails with the file's name" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", {"title" => "日本語"})
      assert_match(/01\.yml: .*empty key/, assert_raises(Handbook::Importer::InvalidFile) { import(dir) }.message)

      write(dir, "01.yml", {"title" => 2024})
      assert_match(/01\.yml: a section needs a title/, assert_raises(Handbook::Importer::InvalidFile) { import(dir) }.message)
    end
  end

  test "adoption skips a record another key already owns" do
    import
    Handbook::Page.find_by!(title: "Signing in").update!(title: "Passwords")
    Dir.mktmpdir do |dir|
      FileUtils.cp(Dir[File.join(DIR, "*.yml")], dir)
      data = YAML.safe_load_file(File.join(dir, "01_basics.yml"))
      data["pages"] << {"title" => "Passwords"}
      write(dir, "01_basics.yml", data)

      assert_difference "Handbook::Page.count" do
        import(dir)
      end
    end
  end

  test "deleting a record keeps its import row as a tombstone, without its id" do
    import
    entry = Handbook::Entry.find_by!(title: "How to sign in")
    row = Handbook::Import.find_by!(record: entry)
    entry.destroy!

    assert_nil row.reload.record_id
  end

  def page_with_contexts(contexts) = {"title" => "S", "pages" => [{"title" => "P", "contexts" => contexts}]}

  test "contexts take their route from the host, or keep the pattern alone where it has none" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", page_with_contexts(["/books/:id", "/spa-only/:id"]))
      import(dir)

      contexts = Handbook::Page.find_by!(title: "P").contexts.order(:pattern).pluck(:pattern, :controller_path, :action_name)
      assert_equal [["/books/:id", "books", "show"], ["/spa-only/:id", nil, nil]], contexts
    end
  end

  test "a context removed in the app stays removed" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", page_with_contexts(["/books"]))
      import(dir)
      Handbook::Context.find_by!(pattern: "/books").destroy!

      assert_no_difference("Handbook::Context.count") { import(dir) }
    end
  end

  test "contexts must be distinct paths" do
    Dir.mktmpdir do |dir|
      write(dir, "01.yml", page_with_contexts(["/books", "/books/"]))
      assert_match(/duplicate context \/books/, assert_raises(Handbook::Importer::InvalidFile) { import(dir) }.message)

      write(dir, "01.yml", page_with_contexts(["books"]))
      assert_match(/"books" isn't a path/, assert_raises(Handbook::Importer::InvalidFile) { import(dir) }.message)

      write(dir, "01.yml", page_with_contexts("/books"))
      assert_match(/contexts must be a list/, assert_raises(Handbook::Importer::InvalidFile) { import(dir) }.message)

      write(dir, "01.yml", page_with_contexts(nil))
      assert_nothing_raised { import(dir) }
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
