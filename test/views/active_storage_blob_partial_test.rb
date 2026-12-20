require "test_helper"

# Action Text renders attachments through this partial. The default one asks for a resized
# variant, which needs image_processing and libvips; this app has neither.
class ActiveStorageBlobPartialTest < ActionView::TestCase
  test "an image links the original blob, not a variant" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("avatar.png").open, filename: "cover.png", content_type: "image/png")

    render partial: "active_storage/blobs/blob", locals: {blob: blob}

    assert_select "figure.attachment--preview img[src*='/rails/active_storage/blobs/']"
    assert_select "img[src*='representations']", count: 0
    assert_select "img[alt=?]", "cover.png"
  end

  test "a non-image shows its name and size without an image" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("notes"), filename: "notes.txt", content_type: "text/plain")

    render partial: "active_storage/blobs/blob", locals: {blob: blob}

    assert_select "figure.attachment--file"
    assert_select "figure.attachment--preview", count: 0
    assert_select "img", count: 0
    assert_select ".attachment__name", "notes.txt"
  end

  test "an SVG, which Active Storage serves as a download, shows as a file rather than a broken image" do
    svg = '<svg xmlns="http://www.w3.org/2000/svg"/>'
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(svg), filename: "logo.svg", content_type: "image/svg+xml")

    render partial: "active_storage/blobs/blob", locals: {blob: blob}

    assert_select "figure.attachment--file"
    assert_select "figure.attachment--preview", count: 0
    assert_select "img", count: 0
    assert_select ".attachment__name", "logo.svg"
  end

  test "an AVIF, which browsers show and Active Storage serves inline, gets an image" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("avif"), filename: "cover.avif", content_type: "image/avif", identify: false)

    render partial: "active_storage/blobs/blob", locals: {blob: blob}

    assert_select "figure.attachment--preview img"
  end
end
