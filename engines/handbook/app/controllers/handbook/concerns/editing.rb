module Handbook
  module Concerns
    # Shared by the editor controllers: every action needs an editor, and a move takes a direction.
    # JSON (#311) lets an API host's own front end edit help, so the shapes live here.
    module Editing
      extend ActiveSupport::Concern

      include ActionView::RecordIdentifier

      included do
        before_action :require_help_editor!
      end

      private

      def move_record(record, anchor:)
        unless params[:direction].in?(Positioned::DIRECTIONS)
          return request.format.json? ? render(json: {error: "Give direction as up or down"}, status: :bad_request) : head(:bad_request)
        end

        record.move(params[:direction])
        respond_to do |format|
          format.html { redirect_to sections_path(anchor: anchor) }
          format.json { head :no_content }
        end
      end

      # Saved: the HTML redirect, or the record as JSON. Not saved: the form again, or the errors.
      def respond_to_save(record, saved:, json:, status: :ok, form: nil, &redirect)
        respond_to do |format|
          if saved
            format.html(&redirect)
            format.json { render json: json.call, status: status }
          else
            format.html { render form, status: :unprocessable_content }
            format.json { render json: {errors: record.errors.full_messages}, status: :unprocessable_content }
          end
        end
      end

      def respond_to_destroy(&redirect)
        respond_to do |format|
          format.html(&redirect)
          format.json { head :no_content }
        end
      end

      def section_json(section) = {id: section.id, title: section.title, roles: section.roles, position: section.position}

      def editor_page_json(page)
        {
          id: page.id, section_id: page.section_id, title: page.title, roles: page.roles, position: page.position,
          path: page_path(page), contexts: page.contexts.sort_by(&:pattern).map { context_json(it) },
          views_count: page.views_count, helpful_count: page.helpful_count, unhelpful_count: page.unhelpful_count
        }
      end

      def context_json(context) = {id: context.id, page_id: context.page_id, pattern: context.pattern}

      # body is the editable HTML (what Trix loads); body_html is the HTML readers get
      def entry_json(entry, body: false)
        json = {id: entry.id, page_id: entry.page_id, title: entry.title, position: entry.position, anchor: entry.anchor}
        return json unless body

        json.merge(body: entry.body.to_trix_html.to_s, body_html: entry.rich_text_body.to_s)
      end
    end
  end
end
