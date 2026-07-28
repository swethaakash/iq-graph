class CreateDocuments < ActiveRecord::Migration[7.1]
  def change
    create_table :documents do |t|
      t.string :name, null: false
      t.string :drawing_number
      t.string :revision
      t.string :status, default: "pending" # pending -> extracted -> graphed -> scored
      t.string :source_file
      t.text :raw_ocr_text

      t.timestamps
    end
  end
end
