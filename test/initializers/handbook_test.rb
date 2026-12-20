require "test_helper"

class HandbookConfigurationTest < ActiveSupport::TestCase
  test "finds the signed-in user from inside the engine's own controller" do
    controller = help_controller_for(users(:member))

    assert_equal users(:member), Handbook.config.user_for(controller)
    assert_equal %w[member], controller.send(:help_roles)
  end

  test "an engine request with no one signed in has no user" do
    assert_nil Handbook.config.user_for(help_controller_for(nil))
  end

  test "every signed-in user holds the member help role" do
    assert_equal %w[member], Handbook.config.roles_for(users(:member))
  end

  test "moderators and admins keep member pages and add their own" do
    assert_equal %w[member moderator], Handbook.config.roles_for(users(:moderator))
    assert_equal %w[member admin], Handbook.config.roles_for(users(:admin))
  end

  test "a user with both staff roles gets them in a stable order" do
    RoleAssignment.create!(user: users(:admin), role: roles(:moderator))

    assert_equal %w[member admin moderator], Handbook.config.roles_for(users(:admin))
  end

  test "a user with every role removed still sees member pages, like any signed-in user" do
    user = users(:member)
    user.role_assignments.destroy_all

    assert_equal %w[member], Handbook.config.roles_for(user)
  end

  test "signed-out visitors hold no roles" do
    assert_equal [], Handbook.config.roles_for(nil)
  end

  test "only admins edit help" do
    assert Handbook.config.editor?(users(:admin))
    assert_not Handbook.config.editor?(users(:moderator))
    assert_not Handbook.config.editor?(users(:member))
    assert_not Handbook.config.editor?(nil)
  end

  test "the host searches with the Postgres adapter" do
    assert_equal :postgres, Handbook.config.search
  end

  private

  # The way a mounted Handbook controller sees a request: Clearance's middleware has put its
  # session in the env, and that session finds the user from the remember-token cookie.
  def help_controller_for(user)
    request = ActionDispatch::TestRequest.create
    if user
      user.reset_remember_token!
      request.cookie_jar[:remember_token] = user.remember_token
    end
    request.env[:clearance] = Clearance::Session.new(request.env)

    Handbook::ApplicationController.new.tap { it.request = request }
  end
end
