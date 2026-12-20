class AddImportLookupIndexesToBooks < ActiveRecord::Migration[8.1]
  # Concurrently, so building them doesn't block writes to books on a large catalog
  disable_ddl_transaction!

  # The Goodreads import matches every row by ISBN, then lower(title)/lower(author)
  def change
    add_index :books, :isbn, algorithm: :concurrently
    add_index :books, "lower(title), lower(author)", name: "index_books_on_lower_title_and_lower_author", algorithm: :concurrently
  end
end
