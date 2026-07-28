class Document < ApplicationRecord
  has_many :tags, dependent: :destroy
  has_many :line_list_entries, dependent: :destroy
  has_many :quality_issues, dependent: :destroy

  validates :name, presence: true

  def quality_score
    # Simple weighted score: starts at 100, high issues cost the most.
    # Not meant to be a rigorous metric -- meant to be an at-a-glance signal
    # that's easy to explain in a demo ("100 minus what it costs you").
    weights = { "high" => 15, "medium" => 7, "low" => 3, "info" => 0 }
    penalty = quality_issues.sum { |i| weights.fetch(i.severity, 0) }
    [100 - penalty, 0].max
  end
end
