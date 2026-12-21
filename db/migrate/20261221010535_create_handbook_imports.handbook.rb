# This migration comes from handbook (originally 20261221010000)
# One row per record handbook:import has ever created or adopted. The row outlives its record,
# so help deleted in the app isn't recreated by the next import.
class CreateHandbookImports < ActiveRecord::Migration[8.1]
  def change
    create_table :handbook_imports do |t|
      t.string :key, null: false
      t.string :record_type, null: false
      t.bigint :record_id, null: false
      t.timestamps
    end
    add_index :handbook_imports, :key, unique: true
    add_index :handbook_imports, [:record_type, :record_id]
  end
end
