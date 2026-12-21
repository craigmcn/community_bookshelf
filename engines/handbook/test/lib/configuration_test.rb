require "test_helper"

class Handbook::ConfigurationTest < ActiveSupport::TestCase
  Request = Struct.new(:user_agent)

  setup { @config = Handbook::Configuration.new }
  # The dummy app's initializer configured the shared one; other tests rely on it
  setup { @shared = Handbook.config }
  teardown { Handbook.config = @shared }

  test "defaults give nobody roles or edit rights" do
    assert_equal [], @config.roles_for(Object.new)
    assert_not @config.editor?(Object.new)
    assert_equal :auto, @config.search
  end

  test "user_for refuses to guess until the host sets current_user" do
    assert_raises(Handbook::ConfigurationError) { @config.user_for(Object.new) }

    @config.current_user = ->(controller) { controller.fetch(:user) }
    assert_equal :someone, @config.user_for({user: :someone})
  end

  test "roles_for returns unique strings and none for a signed-out visitor" do
    @config.user_roles = ->(_user) { [:member, "member", :admin] }

    assert_equal %w[member admin], @config.roles_for(Object.new)
    assert_equal [], @config.roles_for(nil)
  end

  test "roles_for accepts a single role or nil from the host" do
    @config.user_roles = ->(_user) { :member }
    assert_equal %w[member], @config.roles_for(Object.new)

    @config.user_roles = ->(_user) {}
    assert_equal [], @config.roles_for(Object.new)
  end

  test "editor? never calls can_edit for a signed-out visitor" do
    @config.can_edit = ->(user) { user.admin? }

    assert_not @config.editor?(nil)
  end

  test "editor? follows can_edit for a signed-in user" do
    @config.can_edit = ->(user) { user == :admin }

    assert @config.editor?(:admin)
    assert_not @config.editor?(:member)
  end

  test "the default count_views skips editors and bots" do
    @config.can_edit = ->(user) { user == :admin }
    browser = Request.new("Mozilla/5.0")

    assert @config.count_view?(:member, browser)
    assert @config.count_view?(nil, browser)
    assert_not @config.count_view?(:admin, browser)
    assert_not @config.count_view?(:member, Request.new("Googlebot/2.1"))
    assert @config.count_view?(nil, Request.new(nil))
  end

  test "callables must respond to call" do
    error = assert_raises(ArgumentError) { @config.can_edit = true }
    assert_match "config.can_edit", error.message
  end

  test "search accepts only known adapters" do
    @config.search = "postgres"
    assert_equal :postgres, @config.search

    assert_raises(ArgumentError) { @config.search = :sqlite }
    assert_raises(ArgumentError) { @config.search = :mysql }
    assert_raises(ArgumentError) { @config.search = nil }
  end

  test "available_roles are unique strings, none by default" do
    assert_equal [], @config.available_roles

    @config.available_roles = [:member, "admin", :member]
    assert_equal %w[member admin], @config.available_roles
  end

  test "Handbook.configure yields the shared configuration" do
    Handbook.config = Handbook::Configuration.new
    Handbook.configure { |c| c.can_edit = ->(_user) { true } }

    assert Handbook.config.editor?(Object.new)
  end

  test "layout defaults to the engine's own and takes a host layout name" do
    assert_equal "handbook/application", @config.layout

    @config.layout = "application"
    assert_equal "application", @config.layout
    assert_raises(ArgumentError) { @config.layout = nil }
  end
end
