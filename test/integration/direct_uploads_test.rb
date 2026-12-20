require "test_helper"

class DirectUploadsTest < ActionDispatch::IntegrationTest
  def upload
    post rails_direct_uploads_url, params: {blob: {filename: "cover.png", byte_size: 6, checksum: Digest::MD5.base64digest("pixels"), content_type: "image/png"}}, as: :json
  end

  test "a signed-out visitor can't create a blob" do
    assert_no_difference("ActiveStorage::Blob.count") { upload }
    assert_response :forbidden
  end

  test "a member or moderator can't either" do
    [users(:member), users(:moderator)].each do |user|
      sign_in_as user
      assert_no_difference("ActiveStorage::Blob.count") { upload }
      assert_response :forbidden
    end
  end

  test "an admin, who edits help, can" do
    sign_in_as users(:admin)
    assert_difference("ActiveStorage::Blob.count") { upload }
    assert_response :success
  end
end
