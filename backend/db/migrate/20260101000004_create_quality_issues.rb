class CreateQualityIssues < ActiveRecord::Migration[7.1]
  def change
    create_table :quality_issues do |t|
      t.references :document, null: false, foreign_key: true
      t.string :tag_value
      t.string :severity, null: false     # high | medium | low | info
      t.string :dimension, null: false    # conformance | completeness | consistency | traceability | accuracy
      t.string :rule, null: false         # machine-readable rule id, e.g. "tag_naming_convention"
      t.text :message, null: false

      t.timestamps
    end

    add_index :quality_issues, [:document_id, :severity]
  end
end
