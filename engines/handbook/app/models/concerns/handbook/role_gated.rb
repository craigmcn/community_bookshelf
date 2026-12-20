module Handbook
  # roles lists who may see the record; an empty list means everyone, signed out included.
  module RoleGated
    extend ActiveSupport::Concern

    included do
      before_validation :normalize_roles
      validate :roles_are_strings
    end

    def public? = roles.empty?

    def visible_to?(user_roles) = public? || roles.intersect?(Array(user_roles))

    private

    def normalize_roles
      self.roles = Array(roles).compact_blank.map { it.is_a?(String) ? it.strip : it }.uniq
    end

    def roles_are_strings
      errors.add(:roles, "must be a list of role names") unless roles.all?(String)
    end
  end
end
