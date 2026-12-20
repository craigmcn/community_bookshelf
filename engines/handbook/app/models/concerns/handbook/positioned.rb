module Handbook
  # Ordering within a parent (pages in a section, entries in a page). New records go last;
  # gaps left by deletes are harmless, since everything orders by position then id.
  module Positioned
    extend ActiveSupport::Concern

    included do
      class_attribute :position_scope, instance_writer: false
      before_validation :append_position, if: -> { position.nil? || position_scope_changed? }
      scope :ordered, -> { order(:position, :id) }
    end

    class_methods do
      def positioned_within(column) = self.position_scope = column
    end

    # Swaps with the neighbour above or below; at either end it does nothing.
    def move(direction)
      up = case direction.to_s
      when "up" then true
      when "down" then false
      else raise ArgumentError, "direction must be up or down, not #{direction.inspect}"
      end
      order = up ? :desc : :asc
      neighbour = siblings.where(up ? "position < ?" : "position > ?", position).reorder(position: order, id: order).first
      return false unless neighbour

      self.class.transaction do
        mine = position
        update_columns(position: neighbour.position, updated_at: Time.current)
        neighbour.update_columns(position: mine, updated_at: Time.current)
      end
      true
    end

    private

    def siblings = position_scope ? self.class.where(position_scope => self[position_scope]) : self.class.all

    def position_scope_changed? = position_scope.present? && persisted? && will_save_change_to_attribute?(position_scope)

    def append_position
      self.position = (siblings.where.not(id: id).maximum(:position) || 0) + 1
    end
  end
end
