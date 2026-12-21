# A host page for the help link helper's tests
class BooksController < ApplicationController
  helper Handbook::ContextHelper

  def index = render(inline: "<ul><%= help_link_for_current_page %></ul>")

  def show = index

  def new = index
end
