class CreateLineListEntries < ActiveRecord::Migration[7.1]
  def change
    create_table :line_list_entries do |t|
      t.references :document, null: false, foreign_key: true
      t.string :line_number
      t.string :from_tag
      t.string :to_tag
      t.string :size_in
      t.string :spec
      t.string :fluid

      t.timestamps
    end
  end
end
