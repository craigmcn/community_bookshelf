# to_prepare, so the concern is re-applied after a development reload; include is idempotent.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.include(HelpEditorUploads)
end
