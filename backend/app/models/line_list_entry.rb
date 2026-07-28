class LineListEntry < ApplicationRecord
  belongs_to :document
  validates :line_number, presence: true
end
