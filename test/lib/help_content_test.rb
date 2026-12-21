require "test_helper"

# db/help is what every environment's seed imports, so it has to load against this app's roles
class HelpContentTest < ActiveSupport::TestCase
  # The engine's fixtures load here too, and share titles with the real content
  setup { Handbook::Section.destroy_all }

  test "the shipped help imports cleanly, and a second import changes nothing" do
    importer = Handbook::Importer.new(Rails.root.join("db/help")).call
    assert_equal [23, 0], [Handbook::Page.count, importer.counts[:differs]]

    again = Handbook::Importer.new(Rails.root.join("db/help")).call
    assert_equal [0, 0, 0], again.counts.values_at(:created, :updated, :differs)
  end

  test "every shipped context is a page of this app" do
    Handbook::Importer.new(Rails.root.join("db/help")).call

    assert Handbook::Context.count >= Handbook::Page.count
    assert_empty Handbook::Context.where(controller_path: nil).pluck(:pattern)
  end

  test "pages restricted to staff sit in staff-only sections" do
    Handbook::Importer.new(Rails.root.join("db/help")).call

    moderating = Handbook::Section.find_by!(title: "Moderating")
    assert_not moderating.visible_to?(Handbook.config.roles_for(users(:member)))
    assert moderating.visible_to?(Handbook.config.roles_for(users(:moderator)))
    assert_not Handbook::Section.find_by!(title: "Administration").visible_to?(Handbook.config.roles_for(users(:moderator)))
  end
end
