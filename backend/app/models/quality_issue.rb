class QualityIssue < ApplicationRecord
  belongs_to :document

  SEVERITIES = %w[high medium low info].freeze
  DIMENSIONS = %w[conformance completeness consistency traceability accuracy].freeze

  validates :severity, inclusion: { in: SEVERITIES }
  validates :dimension, inclusion: { in: DIMENSIONS }
  validates :rule, :message, presence: true
end
