class Tag < ApplicationRecord
  belongs_to :document

  TYPES = %w[equipment valve instrument line naming_violation].freeze
  validates :tag_type, inclusion: { in: TYPES }
  validates :tag_value, presence: true
end
