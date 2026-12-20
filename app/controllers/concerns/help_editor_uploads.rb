# Trix in the help editor is this app's only direct-upload client, and the stock endpoint takes
# uploads from anyone, so only help editors may create blobs this way.
module HelpEditorUploads
  extend ActiveSupport::Concern

  included do
    before_action :require_help_editor_for_upload
  end

  private

  def require_help_editor_for_upload
    head :forbidden unless Handbook.config.editor?(Handbook.config.user_for(self))
  end
end
