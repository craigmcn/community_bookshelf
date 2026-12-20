module Handbook
  # Ordering within a parent (pages in a section, entries in a page). New records go last;
  # gaps left by deletes are harmless, since everything orders by position then id.
  module Positioned
    extend ActiveSupport::Concern

    DIRECTIONS = %w[up down].freeze

    included do
      class_attribute :position_scope, instance_writer: false
      before_save :append_position, if: -> { position.nil? || position_scope_changed? }
      scope :ordered, -> { order(:position, :id) }
    end

    class_methods do
      def positioned_within(column) = self.position_scope = column
    end

    # Swaps with the neighbour above or below, then renumbers the siblings 1..n, so tied
    # positions can't make a move skip a record. Returns false at either end.
    def move(direction)
      raise ArgumentError, "direction must be up or down, not #{direction.inspect}" unless direction.to_s.in?(DIRECTIONS)

      moved = false
      self.class.transaction do
        rows = siblings.lock.ordered.to_a
        index = rows.index { it.id == id }
        other = (direction.to_s == "up") ? index - 1 : index + 1
        if other.between?(0, rows.size - 1)
          rows[index], rows[other] = rows[other], rows[index]
          renumber(rows)
          moved = true
        end
      end
      moved
    end

    private

    def siblings = position_scope ? self.class.where(position_scope => self[position_scope]) : self.class.all

    def position_scope_changed? = position_scope.present? && persisted? && will_save_change_to_attribute?(position_scope)

    def append_position
      self.position = (siblings.where.not(id: id).maximum(:position) || 0) + 1
    end

    # update_columns skips callbacks and touch, so the parent is touched by hand for caches keyed on it.
    def renumber(rows)
      now = Time.current
      rows.each.with_index(1) do |row, number|
        row.update_columns(position: number, updated_at: now) unless row.position == number
        self.position = number if row.id == id
      end
      position_parent&.touch
    end

    def position_parent
      return unless position_scope
      association = self.class.reflect_on_all_associations(:belongs_to).find { it.foreign_key.to_s == position_scope.to_s }
      association && public_send(association.name)
    end
  end
end
