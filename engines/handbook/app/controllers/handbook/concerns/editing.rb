module Handbook
  module Concerns
    # Shared by the editor controllers: every action needs an editor, and a move takes a direction.
    module Editing
      extend ActiveSupport::Concern

      include ActionView::RecordIdentifier

      included do
        before_action :require_help_editor!
      end

      private

      def move_record(record, anchor:)
        record.move(params[:direction])
        redirect_to sections_path(anchor: anchor)
      rescue ArgumentError
        head :bad_request
      end
    end
  end
end
