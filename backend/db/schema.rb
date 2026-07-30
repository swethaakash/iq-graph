# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_01_01_000004) do
  # These are extensions that must be enabled in order to support this database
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

  add_foreign_key "line_list_entries", "documents"
  add_foreign_key "quality_issues", "documents"
  add_foreign_key "tags", "documents"
end
