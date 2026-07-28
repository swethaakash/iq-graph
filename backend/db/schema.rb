ActiveRecord::Schema[7.1].define(version: 2026_01_01_000004) do
  enable_extension "plpgsql"

  create_table "documents", force: :cascade do |t|
    t.string "name", null: false
    t.string "drawing_number"
    t.string "revision"
    t.string "status", default: "pending"
    t.string "source_file"
    t.text "raw_ocr_text"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "tags", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.string "tag_value", null: false
    t.string "tag_type", null: false
    t.float "ocr_confidence"
    t.boolean "conforms_to_standard", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["document_id", "tag_value"], name: "index_tags_on_document_id_and_tag_value"
    t.index ["document_id"], name: "index_tags_on_document_id"
  end

  create_table "line_list_entries", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.string "line_number"
    t.string "from_tag"
    t.string "to_tag"
    t.string "size_in"
    t.string "spec"
    t.string "fluid"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["document_id"], name: "index_line_list_entries_on_document_id"
  end

  create_table "quality_issues", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.string "tag_value"
    t.string "severity", null: false
    t.string "dimension", null: false
    t.string "rule", null: false
    t.text "message", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["document_id", "severity"], name: "index_quality_issues_on_document_id_and_severity"
    t.index ["document_id"], name: "index_quality_issues_on_document_id"
  end

  add_foreign_key "tags", "documents"
  add_foreign_key "line_list_entries", "documents"
  add_foreign_key "quality_issues", "documents"
end
