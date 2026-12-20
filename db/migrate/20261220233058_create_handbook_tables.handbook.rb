# This migration comes from handbook (originally 20261220220000)
# The design's five tables (entry versions come later). Roles are JSON arrays rather than a
# Postgres array so the engine also runs on MySQL; an empty array means public.
class CreateHandbookTables < ActiveRecord::Migration[8.1]
  def change
    create_table :handbook_sections do |t|
      t.string :title, null: false
      t.integer :position, null: false
      t.json :roles, null: false, default: []
      t.timestamps
    end
    add_index :handbook_sections, :position

    create_table :handbook_pages do |t|
      t.references :section, null: false, foreign_key: {to_table: :handbook_sections}, index: false
      t.string :title, null: false
      t.integer :position, null: false
      t.json :roles, null: false, default: []
      t.integer :views_count, null: false, default: 0
      t.integer :helpful_count, null: false, default: 0
      t.integer :unhelpful_count, null: false, default: 0
      t.timestamps
    end
    add_index :handbook_pages, [:section_id, :position]

    create_table :handbook_entries do |t|
      t.references :page, null: false, foreign_key: {to_table: :handbook_pages}, index: false
      t.string :title, null: false
      t.integer :position, null: false
      t.text :search_text
      t.timestamps
    end
    add_index :handbook_entries, [:page_id, :position]

    create_table :handbook_contexts do |t|
      t.references :page, null: false, foreign_key: {to_table: :handbook_pages}, index: false
      t.string :pattern, null: false
      t.string :controller_path
      t.string :action_name
      t.timestamps
    end
    add_index :handbook_contexts, [:page_id, :pattern], unique: true
    add_index :handbook_contexts, [:controller_path, :action_name]

    # voter_id is the host's user id, with no foreign key: the engine doesn't know its users table
    create_table :handbook_votes do |t|
      t.references :page, null: false, foreign_key: {to_table: :handbook_pages}, index: false
      t.bigint :voter_id
      t.string :voter_token
      t.boolean :helpful, null: false
      t.timestamps
    end
    add_index :handbook_votes, [:page_id, :voter_id], unique: true
    add_index :handbook_votes, [:page_id, :voter_token], unique: true
  end
end
