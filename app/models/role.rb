class Role < ApplicationRecord
  has_many :role_assignments, dependent: :destroy
  has_many :users, through: :role_assignments

  validates :name, presence: true, uniqueness: true

  # Taken by every change that can leave the app without an admin (role updates, account
  # deletion), so two concurrent ones queue and the second sees the first's sole-admin result.
  def self.lock_admin!
    lock.find_by(name: "admin")
  end
end
