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

ActiveRecord::Schema[8.1].define(version: 2026_12_21_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "handbook_contexts", force: :cascade do |t|
    t.bigint "page_id", null: false
    t.string "pattern", null: false
    t.string "controller_path"
    t.string "action_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["controller_path", "action_name"], name: "index_handbook_contexts_on_controller_path_and_action_name"
    t.index ["page_id", "pattern"], name: "index_handbook_contexts_on_page_id_and_pattern", unique: true
  end

  create_table "handbook_entries", force: :cascade do |t|
    t.bigint "page_id", null: false
    t.string "title", null: false
    t.integer "position", null: false
    t.text "search_text"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["page_id", "position"], name: "index_handbook_entries_on_page_id_and_position"
  end

  create_table "handbook_imports", force: :cascade do |t|
    t.string "key", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_handbook_imports_on_key", unique: true
    t.index ["record_type", "record_id"], name: "index_handbook_imports_on_record_type_and_record_id"
  end

  create_table "handbook_pages", force: :cascade do |t|
    t.bigint "section_id", null: false
    t.string "title", null: false
    t.integer "position", null: false
    t.json "roles", null: false
    t.integer "views_count", default: 0, null: false
    t.integer "helpful_count", default: 0, null: false
    t.integer "unhelpful_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["section_id", "position"], name: "index_handbook_pages_on_section_id_and_position"
  end

  create_table "handbook_sections", force: :cascade do |t|
    t.string "title", null: false
    t.integer "position", null: false
    t.json "roles", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position"], name: "index_handbook_sections_on_position"
  end

  create_table "handbook_votes", force: :cascade do |t|
    t.bigint "page_id", null: false
    t.bigint "voter_id"
    t.string "voter_token"
    t.boolean "helpful", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["page_id", "voter_id"], name: "index_handbook_votes_on_page_id_and_voter_id", unique: true
    t.index ["page_id", "voter_token"], name: "index_handbook_votes_on_page_id_and_voter_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "handbook_contexts", "handbook_pages", column: "page_id"
  add_foreign_key "handbook_entries", "handbook_pages", column: "page_id"
  add_foreign_key "handbook_pages", "handbook_sections", column: "section_id"
  add_foreign_key "handbook_votes", "handbook_pages", column: "page_id"
end
