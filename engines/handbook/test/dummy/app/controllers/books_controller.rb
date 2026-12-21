# A host page for the help link and panel helpers' tests
class BooksController < ApplicationController
  helper Handbook::ContextHelper

  def index = render(inline: "<ul><%= help_link_for_current_page %></ul><%= help_panel_for_current_page %>")

  def show = index

  def new = index
end
