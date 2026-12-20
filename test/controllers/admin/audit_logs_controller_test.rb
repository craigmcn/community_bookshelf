require "test_helper"

class Admin::AuditLogsControllerTest < ActionDispatch::IntegrationTest
  test "guest is redirected to sign in" do
    get admin_audit_logs_url
    assert_redirected_to sign_in_path
  end

  test "member gets forbidden" do
    sign_in_as users(:member)
    get admin_audit_logs_url
    assert_response :forbidden
  end

  test "moderator gets forbidden" do
    sign_in_as users(:moderator)
    get admin_audit_logs_url
    assert_response :forbidden
  end

  test "admin can list audit log entries" do
    AuditLog.create!(actor: users(:admin), action: "destroy_book", subject: books(:one), details: {title: "Some Book"})

    sign_in_as users(:admin)
    get admin_audit_logs_url

    assert_response :success
    assert_match "Some Book", @response.body
  end

  test "a role change names the user and reads from old to new roles" do
    AuditLog.create!(actor: users(:admin), action: "update_roles", subject: users(:member),
      details: {email: "member@example.com", from: ["member"], to: ["member", "moderator"]})
    AuditLog.create!(actor: users(:admin), action: "update_roles", subject: users(:moderator),
      details: {from: ["moderator"], to: []})

    sign_in_as users(:admin)
    get admin_audit_logs_url

    assert_match "member@example.com: member → member, moderator", @response.body
    assert_match "— <span class=\"text-muted small\">moderator → no roles</span>", @response.body
  end
end
