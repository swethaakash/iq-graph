class CreateTags < ActiveRecord::Migration[7.1]
  def change
    create_table :tags do |t|
      t.references :document, null: false, foreign_key: true
      t.string :tag_value, null: false          # e.g. "XV-220" or "L-101-6\"-CS"
      t.string :tag_type, null: false           # equipment | valve | instrument | line | naming_violation
      t.float :ocr_confidence
      t.boolean :conforms_to_standard, default: true

      t.timestamps
    end

    add_index :tags, [:document_id, :tag_value]
  end
end
