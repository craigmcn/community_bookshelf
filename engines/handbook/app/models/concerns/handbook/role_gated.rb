module Handbook
  # roles lists who may see the record; an empty list means everyone, signed out included.
  module RoleGated
    extend ActiveSupport::Concern

    included do
      # A model default, not a column one: MySQL can't give a JSON column a literal default
      attribute :roles, default: -> { [] }
      before_validation :normalize_roles
      validate :roles_are_known
    end

    def public? = roles.empty?

    def visible_to?(user_roles) = public? || roles.intersect?(Array(user_roles))

    private

    def normalize_roles
      self.roles = Array(roles).compact_blank.map { it.is_a?(String) ? it.strip : it }.uniq
    end

    # A misspelt role would match nobody, so it's an error rather than a silent lockout.
    # With no available_roles configured, any string is allowed.
    def roles_are_known
      return errors.add(:roles, "must be a list of role names") unless roles.all?(String)

      known = Handbook.config.available_roles
      unknown = roles - known
      errors.add(:roles, "includes unknown roles: #{unknown.join(", ")}") if known.any? && unknown.any?
    end
  end
end
