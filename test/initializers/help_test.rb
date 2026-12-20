require "test_helper"

class HelpConfigurationTest < ActiveSupport::TestCase
  test "every signed-in user holds the member help role" do
    assert_equal %w[member], Help.config.roles_for(users(:member))
  end

  test "moderators and admins keep member pages and add their own" do
    assert_equal %w[member moderator], Help.config.roles_for(users(:moderator))
    assert_equal %w[member admin], Help.config.roles_for(users(:admin))
  end

  test "a user with every role removed still sees member pages, like any signed-in user" do
    user = users(:member)
    user.role_assignments.destroy_all

    assert_equal %w[member], Help.config.roles_for(user)
  end

  test "signed-out visitors hold no roles" do
    assert_equal [], Help.config.roles_for(nil)
  end

  test "only admins edit help" do
    assert Help.config.editor?(users(:admin))
    assert_not Help.config.editor?(users(:moderator))
    assert_not Help.config.editor?(users(:member))
    assert_not Help.config.editor?(nil)
  end

  test "the host searches with the Postgres adapter" do
    assert_equal :postgres, Help.config.search
  end
end
