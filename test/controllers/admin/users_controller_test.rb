require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  test "guest is redirected to sign in" do
    get admin_users_url
    assert_redirected_to sign_in_path
  end

  test "member gets forbidden" do
    sign_in_as users(:member)
    get admin_users_url
    assert_response :forbidden
  end

  test "admin can list users" do
    sign_in_as users(:admin)
    get admin_users_url
    assert_response :success
  end

  test "admin can update a user role" do
    sign_in_as users(:admin)
    patch admin_user_url(users(:member)), params: {user: {role_ids: [roles(:moderator).id]}}
    assert_redirected_to admin_users_path
    assert users(:member).reload.moderator?
  end

  test "updating a user's roles writes an audit log entry" do
    admin = users(:admin)
    sign_in_as admin

    assert_difference "AuditLog.count", 1 do
      patch admin_user_url(users(:member)), params: {user: {role_ids: [roles(:moderator).id]}}
    end

    audit_log = AuditLog.last
    assert_equal admin, audit_log.actor
    assert_equal "update_roles", audit_log.action
    assert_equal users(:member), audit_log.subject
    assert_equal ["member"], audit_log.details["from"]
    assert_equal ["moderator"], audit_log.details["to"]
    assert_equal users(:member).email, audit_log.details["email"]
  end

  test "the only admin can't remove their own admin role" do
    sign_in_as users(:admin)

    assert_no_difference "AuditLog.count" do
      patch admin_user_url(users(:admin)), params: {user: {role_ids: [roles(:member).id]}}
    end

    assert_redirected_to edit_admin_user_path(users(:admin))
    assert_equal "Can't remove the admin role from the only admin.", flash[:alert]
    assert users(:admin).reload.admin?
  end

  test "dropping your own admin role rechecks after taking the lock" do
    other_admin = User.create!(email: "otheradmin@example.com", password: User::DEFAULT_PASSWORD, roles: [roles(:admin)])
    sign_in_as users(:admin)

    while_taking_admin_lock(-> { other_admin.roles = [] }) do
      patch admin_user_url(users(:admin)), params: {user: {role_ids: [roles(:member).id]}}
    end

    assert_redirected_to edit_admin_user_path(users(:admin))
    assert users(:admin).reload.admin?
  end

  test "the only admin can't drop admin with an empty list, but can drop other roles" do
    users(:admin).roles << roles(:moderator)
    sign_in_as users(:admin)

    patch admin_user_url(users(:admin)), params: {user: {}}
    assert_redirected_to edit_admin_user_path(users(:admin))

    patch admin_user_url(users(:admin)), params: {user: {role_ids: [roles(:admin).id]}}
    assert_redirected_to admin_users_path
    assert_equal ["admin"], users(:admin).reload.roles.pluck(:name)
  end

  test "an admin can drop their own admin role while another admin remains" do
    users(:moderator).roles << roles(:admin)
    sign_in_as users(:admin)

    patch admin_user_url(users(:admin)), params: {user: {role_ids: [roles(:member).id]}}

    assert_redirected_to admin_users_path
    assert_not users(:admin).reload.admin?
  end

  test "user list excludes the deleted-user placeholder" do
    placeholder = User.deleted_placeholder

    sign_in_as users(:admin)
    get admin_users_url

    assert_response :success
    assert_not_includes @response.body, placeholder.email
  end

  test "the deleted-user placeholder can't be reached directly via edit" do
    placeholder = User.deleted_placeholder

    sign_in_as users(:admin)
    get edit_admin_user_url(placeholder)

    assert_response :not_found
  end

  test "the deleted-user placeholder can't be reached directly via update" do
    placeholder = User.deleted_placeholder

    sign_in_as users(:admin)
    patch admin_user_url(placeholder), params: {user: {role_ids: [roles(:admin).id]}}

    assert_response :not_found
    assert_not placeholder.reload.admin?
  end
end
