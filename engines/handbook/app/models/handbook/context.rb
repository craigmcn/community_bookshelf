module Handbook
  # Links an app page to a help page: by its path pattern (/books/:id), and by the controller and
  # action the host's routes give it, which also covers paths with no pattern of their own (/).
  class Context < ApplicationRecord
    belongs_to :page, inverse_of: :contexts
    has_many :imports, as: :record, dependent: :nullify

    before_validation { self.pattern = RouteRecognizer.normalize(pattern) || pattern }

    validates :pattern, presence: true, length: {maximum: 255}, uniqueness: {scope: :page_id}
    validates :pattern, format: {with: %r{\A/[^?#\s]*\z}, message: "must be a path, such as /books/:id"}, allow_blank: true

    # A failed create or update re-renders its form, which is when its help is most wanted
    RERENDERED_ACTIONS = {"create" => "new", "update" => "edit"}.freeze

    def self.for_route(controller_path, action_name)
      return none if controller_path.blank?

      where(controller_path: controller_path, action_name: [action_name, RERENDERED_ACTIONS[action_name]].compact)
    end

    # :id matches one segment and *path the rest, so the pattern works for any host's URLs
    def matches?(path) = regexp.match?(path)

    # Literal segments outrank parameters, so /books/new beats /books/:id for /books/new
    def specificity = pattern.split("/").count { !it.empty? && !it.start_with?(":", "*") }

    private

    def regexp
      @regexps ||= {}
      @regexps[pattern] ||= begin
        parts = pattern.split("/", -1).map do |segment|
          case segment
          when /\A:/ then "[^/]+"
          when /\A\*/ then ".+"
          else Regexp.escape(segment)
          end
        end
        /\A#{parts.join("/")}\z/
      end
    end
  end
end
