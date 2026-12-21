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

ActiveRecord::Schema[8.1].define(version: 2026_12_21_010535) do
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
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activities", force: :cascade do |t|
    t.string "action", null: false
    t.datetime "created_at", null: false
    t.bigint "reading_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["reading_id"], name: "index_activities_on_reading_id"
    t.index ["user_id", "created_at"], name: "index_activities_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_activities_on_user_id"
  end

  create_table "api_tokens", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at"
    t.datetime "last_used_at"
    t.string "name", null: false
    t.string "scopes", default: [], null: false, array: true
    t.string "token_digest", null: false
    t.string "token_prefix", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["token_prefix"], name: "index_api_tokens_on_token_prefix", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "audit_logs", force: :cascade do |t|
    t.string "action", null: false
    t.bigint "actor_id", null: false
    t.datetime "created_at", null: false
    t.jsonb "details", default: {}, null: false
    t.bigint "subject_id", null: false
    t.string "subject_type", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_audit_logs_on_actor_id"
    t.index ["created_at"], name: "index_audit_logs_on_created_at"
    t.index ["subject_type", "subject_id"], name: "index_audit_logs_on_subject"
  end

  create_table "books", force: :cascade do |t|
    t.bigint "added_by_id", null: false
    t.string "author"
    t.string "cover_url"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "isbn"
    t.integer "page_count"
    t.date "published_on"
    t.bigint "series_id"
    t.integer "series_position"
    t.string "subjects", default: [], null: false, array: true
    t.string "title"
    t.datetime "updated_at", null: false
    t.index "lower((title)::text), lower((author)::text)", name: "index_books_on_lower_title_and_lower_author"
    t.index ["added_by_id"], name: "index_books_on_added_by_id"
    t.index ["isbn"], name: "index_books_on_isbn"
    t.index ["series_id"], name: "index_books_on_series_id"
  end

  create_table "buddy_read_messages", force: :cascade do |t|
    t.text "body", null: false
    t.bigint "buddy_read_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["buddy_read_id", "created_at"], name: "index_buddy_read_messages_on_buddy_read_id_and_created_at"
    t.index ["buddy_read_id"], name: "index_buddy_read_messages_on_buddy_read_id"
    t.index ["user_id"], name: "index_buddy_read_messages_on_user_id"
  end

  create_table "buddy_reads", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.datetime "created_at", null: false
    t.bigint "initiator_id", null: false
    t.bigint "partner_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_buddy_reads_on_book_id"
    t.index ["initiator_id"], name: "index_buddy_reads_on_initiator_id"
    t.index ["partner_id"], name: "index_buddy_reads_on_partner_id"
    t.check_constraint "initiator_id <> partner_id", name: "buddy_reads_no_self_pair"
  end

  create_table "club_memberships", force: :cascade do |t|
    t.bigint "club_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["club_id", "user_id"], name: "index_club_memberships_on_club_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_club_memberships_on_user_id"
  end

  create_table "club_posts", force: :cascade do |t|
    t.text "body", null: false
    t.bigint "club_id", null: false
    t.datetime "created_at", null: false
    t.boolean "spoiler", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["club_id", "created_at"], name: "index_club_posts_on_club_id_and_created_at"
    t.index ["user_id"], name: "index_club_posts_on_user_id"
  end

  create_table "clubs", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id", null: false
    t.text "description"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_clubs_on_book_id"
    t.index ["created_by_id"], name: "index_clubs_on_created_by_id"
  end

  create_table "favorite_genres", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "tag_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["tag_id"], name: "index_favorite_genres_on_tag_id"
    t.index ["user_id", "tag_id"], name: "index_favorite_genres_on_user_id_and_tag_id", unique: true
    t.index ["user_id"], name: "index_favorite_genres_on_user_id"
  end

  create_table "follows", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "followed_id", null: false
    t.bigint "follower_id", null: false
    t.datetime "updated_at", null: false
    t.index ["followed_id"], name: "index_follows_on_followed_id"
    t.index ["follower_id", "followed_id"], name: "index_follows_on_follower_id_and_followed_id", unique: true
    t.index ["follower_id"], name: "index_follows_on_follower_id"
    t.check_constraint "follower_id <> followed_id", name: "follows_no_self_follow"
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

  create_table "notifications", force: :cascade do |t|
    t.bigint "actor_id", null: false
    t.datetime "created_at", null: false
    t.datetime "digested_at"
    t.bigint "notifiable_id", null: false
    t.string "notifiable_type", null: false
    t.string "notification_type", null: false
    t.datetime "read_at"
    t.bigint "recipient_id", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_notifications_on_actor_id"
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable"
    t.index ["recipient_id", "read_at"], name: "index_notifications_on_recipient_id_and_read_at"
    t.index ["recipient_id"], name: "index_notifications_on_recipient_id"
  end

  create_table "reading_challenges", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "goal", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.integer "year", null: false
    t.index ["user_id", "year"], name: "index_reading_challenges_on_user_id_and_year", unique: true
    t.index ["user_id"], name: "index_reading_challenges_on_user_id"
    t.check_constraint "goal > 0", name: "reading_challenges_goal_positive"
  end

  create_table "readings", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "finished_on"
    t.integer "format"
    t.boolean "is_review_public", default: true, null: false
    t.integer "progress_percent"
    t.integer "rating"
    t.text "review"
    t.date "started_on"
    t.integer "status"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["book_id"], name: "index_readings_on_book_id"
    t.index ["user_id"], name: "index_readings_on_user_id"
    t.check_constraint "progress_percent IS NULL OR progress_percent >= 0 AND progress_percent <= 100", name: "readings_progress_percent_range"
  end

  create_table "review_comments", force: :cascade do |t|
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.bigint "reading_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["reading_id", "created_at"], name: "index_review_comments_on_reading_id_and_created_at"
    t.index ["user_id"], name: "index_review_comments_on_user_id"
  end

  create_table "review_likes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "reading_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["reading_id"], name: "index_review_likes_on_reading_id"
    t.index ["user_id", "reading_id"], name: "index_review_likes_on_user_id_and_reading_id", unique: true
  end

  create_table "role_assignments", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "role_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["role_id"], name: "index_role_assignments_on_role_id"
    t.index ["user_id", "role_id"], name: "index_role_assignments_on_user_id_and_role_id", unique: true
    t.index ["user_id"], name: "index_role_assignments_on_user_id"
  end

  create_table "roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_roles_on_name", unique: true
  end

  create_table "series", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_series_on_name", unique: true
  end

  create_table "shelf_books", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.datetime "created_at", null: false
    t.bigint "shelf_id", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_shelf_books_on_book_id"
    t.index ["shelf_id", "book_id"], name: "index_shelf_books_on_shelf_id_and_book_id", unique: true
    t.index ["shelf_id"], name: "index_shelf_books_on_shelf_id"
  end

  create_table "shelves", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id", "name"], name: "index_shelves_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_shelves_on_user_id"
  end

  create_table "taggings", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.datetime "created_at", null: false
    t.bigint "tag_id", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "tag_id"], name: "index_taggings_on_book_id_and_tag_id", unique: true
    t.index ["book_id"], name: "index_taggings_on_book_id"
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "category", default: "genre", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_tags_on_category"
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "user_badges", force: :cascade do |t|
    t.datetime "awarded_at", null: false
    t.string "badge_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id", "badge_key"], name: "index_user_badges_on_user_id_and_badge_key", unique: true
    t.index ["user_id"], name: "index_user_badges_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.text "bio"
    t.string "confirmation_token", limit: 128
    t.datetime "created_at", null: false
    t.string "email"
    t.datetime "email_confirmation_sent_at"
    t.string "email_confirmation_token"
    t.datetime "email_confirmed_at"
    t.string "encrypted_password", limit: 128
    t.string "name"
    t.string "remember_token", limit: 128
    t.datetime "updated_at", null: false
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["email_confirmation_token"], name: "index_users_on_email_confirmation_token", unique: true
    t.index ["remember_token"], name: "index_users_on_remember_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activities", "readings"
  add_foreign_key "activities", "users"
  add_foreign_key "api_tokens", "users"
  add_foreign_key "audit_logs", "users", column: "actor_id"
  add_foreign_key "books", "series"
  add_foreign_key "books", "users", column: "added_by_id"
  add_foreign_key "buddy_read_messages", "buddy_reads"
  add_foreign_key "buddy_read_messages", "users"
  add_foreign_key "buddy_reads", "books"
  add_foreign_key "buddy_reads", "users", column: "initiator_id"
  add_foreign_key "buddy_reads", "users", column: "partner_id"
  add_foreign_key "club_memberships", "clubs"
  add_foreign_key "club_memberships", "users"
  add_foreign_key "club_posts", "clubs"
  add_foreign_key "club_posts", "users"
  add_foreign_key "clubs", "books"
  add_foreign_key "clubs", "users", column: "created_by_id"
  add_foreign_key "favorite_genres", "tags"
  add_foreign_key "favorite_genres", "users"
  add_foreign_key "follows", "users", column: "followed_id"
  add_foreign_key "follows", "users", column: "follower_id"
  add_foreign_key "handbook_contexts", "handbook_pages", column: "page_id"
  add_foreign_key "handbook_entries", "handbook_pages", column: "page_id"
  add_foreign_key "handbook_pages", "handbook_sections", column: "section_id"
  add_foreign_key "handbook_votes", "handbook_pages", column: "page_id"
  add_foreign_key "notifications", "users", column: "actor_id"
  add_foreign_key "notifications", "users", column: "recipient_id"
  add_foreign_key "reading_challenges", "users"
  add_foreign_key "readings", "books"
  add_foreign_key "readings", "users"
  add_foreign_key "review_comments", "readings"
  add_foreign_key "review_comments", "users"
  add_foreign_key "review_likes", "readings"
  add_foreign_key "review_likes", "users"
  add_foreign_key "role_assignments", "roles"
  add_foreign_key "role_assignments", "users"
  add_foreign_key "shelf_books", "books"
  add_foreign_key "shelf_books", "shelves"
  add_foreign_key "shelves", "users"
  add_foreign_key "taggings", "books"
  add_foreign_key "taggings", "tags"
  add_foreign_key "user_badges", "users"
end
