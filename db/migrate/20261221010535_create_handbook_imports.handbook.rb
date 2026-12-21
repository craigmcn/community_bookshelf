# This migration comes from handbook (originally 20261221010000)
# One row per record handbook:import has created or adopted. Its record columns are nulled when
# the record is deleted in the app, and the row stays, so the next import doesn't recreate it.
class CreateHandbookImports < ActiveRecord::Migration[8.1]
  def change
    create_table :handbook_imports do |t|
      t.string :key, null: false
      t.string :record_type
      t.bigint :record_id
      # Of the record as last imported, to tell "unchanged since import" from "edited in the app"
      t.string :digest
      t.timestamps
    end
    add_index :handbook_imports, :key, unique: true
    add_index :handbook_imports, [:record_type, :record_id]
  end
end
