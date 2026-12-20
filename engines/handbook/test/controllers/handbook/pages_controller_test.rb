require "test_helper"

class Handbook::PagesControllerTest < ActionDispatch::IntegrationTest
  EDITOR = {"X-Test-User" => "admin"}.freeze

  test "an editor adds a page to a section, last in it" do
    section = handbook_sections(:getting_started)
    assert_difference "section.pages.count" do
      post handbook.section_pages_path(section), params: {page: {title: "Lists", roles: ["member"]}}, headers: EDITOR
    end

    page = section.pages.reload.last
    assert_equal ["Lists", %w[member], 4], [page.title, page.roles, page.position]
  end

  test "the new page form doesn't offer a section, since the URL names it" do
    get handbook.new_section_page_path(handbook_sections(:getting_started)), headers: EDITOR

    assert_response :success
    assert_select "select[name='page[section_id]']", count: 0
  end

  test "an editor moves a page to another section" do
    page = handbook_pages(:passwords)
    patch handbook.page_path(page), params: {page: {title: page.title, section_id: handbook_sections(:moderating).id}}, headers: EDITOR

    assert_redirected_to handbook.sections_path(anchor: "page_#{page.id}")
    assert_equal [handbook_sections(:moderating), 2], [page.reload.section, page.position]
  end

  test "a new page can't name another section in its params" do
    post handbook.section_pages_path(handbook_sections(:getting_started)),
      params: {page: {title: "Lists", section_id: handbook_sections(:moderating).id}}, headers: EDITOR

    assert_equal handbook_sections(:getting_started), Handbook::Page.find_by!(title: "Lists").section
  end

  test "a move to a section that doesn't exist shows the form again" do
    page = handbook_pages(:passwords)
    patch handbook.page_path(page), params: {page: {title: page.title, section_id: 0}}, headers: EDITOR

    assert_response :unprocessable_content
    assert_select "a[href='#{handbook.sections_path(anchor: "page_#{page.id}")}']", "Cancel"
  end

  test "a page without a title is shown again with the error" do
    patch handbook.page_path(handbook_pages(:passwords)), params: {page: {title: " "}}, headers: EDITOR

    assert_response :unprocessable_content
    assert_select ".alert-danger", /Title can't be blank/
  end

  test "an editor deletes a page and its entries" do
    assert_difference "Handbook::Entry.count", -2 do
      delete handbook.page_path(handbook_pages(:signing_in)), headers: EDITOR
    end
  end

  test "moving a page down reorders its section" do
    patch handbook.move_page_path(handbook_pages(:signing_in)), params: {direction: "down"}, headers: EDITOR

    assert_equal %i[passwords signing_in shelf].map { handbook_pages(it) }, handbook_sections(:getting_started).pages.reload.to_a
  end
end
