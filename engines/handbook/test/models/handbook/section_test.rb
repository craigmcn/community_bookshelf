require "test_helper"

class Handbook::SectionTest < ActiveSupport::TestCase
  test "needs a title" do
    section = Handbook::Section.new(title: " ")

    assert_not section.valid?
    assert_includes section.errors[:title], "can't be blank"
  end

  test "an empty roles list is public, and visible to a signed-out visitor" do
    section = handbook_sections(:getting_started)

    assert section.public?
    assert section.visible_to?([])
  end

  test "a restricted section is visible only to a role it lists" do
    section = handbook_sections(:moderating)

    assert section.visible_to?(%w[member moderator])
    assert_not section.visible_to?(%w[member])
    assert_not section.visible_to?([])
  end

  test "roles from a form drop blanks and duplicates" do
    section = Handbook::Section.create!(title: "Admin", roles: ["", "admin", " admin ", nil])

    assert_equal %w[admin], section.reload.roles
  end

  test "roles must be names" do
    section = Handbook::Section.new(title: "Admin", roles: [1])

    assert_not section.valid?
    assert_includes section.errors[:roles], "must be a list of role names"
  end

  test "an unknown role is an error, so a typo can't hide a section from everyone" do
    section = Handbook::Section.new(title: "Admin", roles: %w[admim])

    assert_not section.valid?
    assert_includes section.errors[:roles], "includes unknown roles: admim"
  end

  test "any role name is allowed when no roles are configured" do
    saved = Handbook.config
    Handbook.config = saved.dup.tap { it.available_roles = [] }

    assert Handbook::Section.new(title: "Admin", roles: %w[staff]).valid?
  ensure
    Handbook.config = saved
  end

  test "a new section with no roles given is public" do
    assert Handbook::Section.new.public?
  end

  test "to_param is the id and a slug of the title" do
    section = handbook_sections(:getting_started)

    assert_equal "#{section.id}-getting-started", section.to_param
    assert_equal section, Handbook::Section.find(section.to_param)
    assert_equal section, Handbook::Section.find("#{section.id}-an-old-title")
  end

  test "deleting a section deletes its pages and their entries" do
    assert_difference ["Handbook::Page.count"], -3 do
      assert_difference "Handbook::Entry.count", -2 do
        handbook_sections(:getting_started).destroy
      end
    end
  end
end
