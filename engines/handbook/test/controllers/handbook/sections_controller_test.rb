require "test_helper"

class Handbook::SectionsControllerTest < ActionDispatch::IntegrationTest
  EDITOR = {"X-Test-User" => "admin"}.freeze

  test "the outline lists every section, page and entry, restricted ones included" do
    get handbook.sections_path, headers: EDITOR

    assert_response :success
    assert_select "h2", /Getting started/
    assert_select "h2", /Moderating/
    assert_select "h3", /Editing and deleting books/
    assert_select "li", /How to sign in and out/
  end

  test "the outline's buttons name what they act on, since every row repeats them" do
    get handbook.sections_path, headers: EDITOR

    assert_select "a[href='#{handbook.edit_section_path(handbook_sections(:getting_started))}']", "Edit: Getting started"
    assert_select "a[href='#{handbook.new_section_page_path(handbook_sections(:getting_started))}']", "Add a Page to Getting started"
    assert_select "a[href='#{handbook.edit_page_path(handbook_pages(:signing_in))}']", /Edit: Signing/
    assert_select "a[href='#{handbook.new_page_entry_path(handbook_pages(:signing_in))}']", /Add an Entry to Signing/
    assert_select "a[href='#{handbook.edit_entry_path(handbook_entries(:sign_in))}']", "Edit: How to sign in and out"
  end

  test "an editor adds a section, with roles from the form's checkboxes" do
    assert_difference "Handbook::Section.count" do
      post handbook.sections_path, params: {section: {title: "Administration", roles: ["", "admin"]}}, headers: EDITOR
    end

    section = Handbook::Section.last
    assert_redirected_to handbook.sections_path(anchor: "section_#{section.id}")
    assert_equal %w[admin], section.roles
    assert_equal 3, section.position
  end

  test "a section without a title is shown again with the error" do
    assert_no_difference "Handbook::Section.count" do
      post handbook.sections_path, params: {section: {title: ""}}, headers: EDITOR
    end

    assert_response :unprocessable_content
    assert_select ".alert-danger", /Title can't be blank/
  end

  test "unticking every role makes a section public" do
    section = handbook_sections(:moderating)
    patch handbook.section_path(section), params: {section: {title: "Moderating", roles: [""]}}, headers: EDITOR

    assert section.reload.public?
  end

  test "the edit form ticks the section's roles" do
    get handbook.edit_section_path(handbook_sections(:moderating)), headers: EDITOR

    assert_select "input[type=checkbox][value=moderator][checked]"
    assert_select "input[type=checkbox][value=member]:not([checked])"
  end

  test "the edit form keeps a stored role that's no longer configured, so saving can't drop it" do
    section = handbook_sections(:moderating)
    section.update_columns(roles: %w[staff])

    get handbook.edit_section_path(section), headers: EDITOR

    assert_select "input[type=checkbox][value=staff][checked]"
  end

  test "an editor deletes a section and its pages" do
    assert_difference "Handbook::Page.count", -3 do
      delete handbook.section_path(handbook_sections(:getting_started)), headers: EDITOR
    end
    assert_redirected_to handbook.sections_path
  end

  test "moving a section reorders the outline" do
    patch handbook.move_section_path(handbook_sections(:moderating)), params: {direction: "up"}, headers: EDITOR

    assert_equal [handbook_sections(:moderating), handbook_sections(:getting_started)], Handbook::Section.ordered.to_a
  end

  test "a move in an unknown direction is a bad request" do
    patch handbook.move_section_path(handbook_sections(:moderating)), params: {direction: "sideways"}, headers: EDITOR

    assert_response :bad_request
  end

  test "a move with no direction is a bad request" do
    patch handbook.move_section_path(handbook_sections(:moderating)), headers: EDITOR

    assert_response :bad_request
  end
end
