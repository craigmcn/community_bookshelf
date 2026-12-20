require "test_helper"

class Handbook::PositionedTest < ActiveSupport::TestCase
  test "a new record goes last within its parent" do
    page = handbook_sections(:getting_started).pages.create!(title: "Lists")

    assert_equal 4, page.position
    assert_equal 2, handbook_sections(:moderating).pages.create!(title: "Series").position
  end

  test "a section goes last among sections" do
    assert_equal 3, Handbook::Section.create!(title: "Administration").position
  end

  test "move swaps with the neighbour and stops at either end" do
    first, second, third = handbook_sections(:getting_started).pages.to_a

    assert second.move(:up)
    assert_equal [second, first, third], handbook_sections(:getting_started).pages.reload.to_a
    assert_not second.reload.move(:up)
    assert_not third.reload.move("down")
  end

  test "move renumbers tied positions, so it never skips a record" do
    handbook_sections(:getting_started).pages.update_all(position: 1)
    first, second, third = handbook_sections(:getting_started).pages.reload.to_a

    assert third.move(:up)
    assert_equal [first, third, second], handbook_sections(:getting_started).pages.reload.to_a
    assert_equal [1, 2, 3], handbook_sections(:getting_started).pages.pluck(:position)
  end

  test "move touches the parent, since update_columns skips touch" do
    section = handbook_sections(:getting_started)
    section.update_columns(updated_at: 1.day.ago)

    handbook_pages(:passwords).move(:up)

    assert_in_delta Time.current, section.reload.updated_at, 5.seconds
  end

  test "move only looks within the same parent" do
    page = handbook_pages(:editing_books)

    assert_not page.move(:up)
    assert_not page.move(:down)
  end

  test "move rejects any direction but up or down" do
    assert_raises(ArgumentError) { handbook_pages(:passwords).move(:sideways) }
  end

  test "moving a page to another section puts it last there" do
    page = handbook_pages(:passwords)
    page.update!(section: handbook_sections(:moderating))

    assert_equal 2, page.position
    assert_equal [handbook_pages(:editing_books), page], handbook_sections(:moderating).pages.reload.to_a
  end
end
