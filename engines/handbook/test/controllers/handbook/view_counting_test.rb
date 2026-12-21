require "test_helper"

# What counts as a view of a page: reads by people, once per page per VIEW_WINDOW per session
class Handbook::ViewCountingTest < ActionDispatch::IntegrationTest
  setup { @page = handbook_pages(:signing_in) }

  def views = @page.reload.views_count

  test "a reader's views count once per window, whether in the panel or on the page" do
    get handbook.page_path(@page)
    get handbook.page_path(@page)
    get handbook.panel_page_path(@page), headers: {"Turbo-Frame" => "handbook_panel_page"}
    assert_equal 1, views

    travel Handbook::Concerns::ViewCounting::VIEW_WINDOW + 1.minute do
      get handbook.page_path(@page, format: :json)
    end
    assert_equal 2, views
  end

  test "editors, bots, prefetches and HEAD requests don't count" do
    get handbook.page_path(@page), headers: {"X-Test-User" => "admin"}
    get handbook.page_path(@page), headers: {"User-Agent" => "Googlebot/2.1"}
    get handbook.page_path(@page), headers: {"X-Sec-Purpose" => "prefetch"}
    get handbook.page_path(@page), headers: {"Sec-Purpose" => "prefetch;prerender"}
    head handbook.page_path(@page)

    assert_equal 0, views
  end

  test "a hidden page isn't counted for a reader who can't see it" do
    get handbook.page_path(handbook_pages(:shelf))

    assert_equal 0, handbook_pages(:shelf).reload.views_count
  end
end
