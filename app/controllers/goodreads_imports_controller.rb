class GoodreadsImportsController < ApplicationController
  MAX_FILE_BYTES = 5.megabytes

  def new
  end

  def create
    file = params[:file]
    return redirect_to new_goodreads_import_path, alert: "Please choose a CSV file to upload." if file.blank? || !file.respond_to?(:read)
    return redirect_to new_goodreads_import_path, alert: "That file is too large (maximum is #{MAX_FILE_BYTES / 1.megabyte}MB)." if file.size > MAX_FILE_BYTES

    result = GoodreadsImport.new(current_user, file.read).call
    notice = "Imported #{result.imported_count} book(s)."
    notice += " Skipped #{result.skipped_count} row(s) that were missing a title/author, already on your shelf, or invalid." if result.skipped_count.positive?
    redirect_to readings_path, notice: notice
  rescue CSV::MalformedCSVError
    redirect_to new_goodreads_import_path, alert: "That file doesn't look like a valid CSV export."
  rescue GoodreadsImport::TooManyRows
    redirect_to new_goodreads_import_path, alert: "That file has more than #{GoodreadsImport::MAX_ROWS.to_fs(:delimited)} books. Split it into smaller files and upload each one; books already imported are skipped."
  rescue GoodreadsImport::AlreadyRunning
    redirect_to new_goodreads_import_path, alert: "An import of yours is already running. Wait for it to finish, then upload again if you need to."
  rescue GoodreadsImport::UnrecognizedFile
    redirect_to new_goodreads_import_path, alert: "That file doesn't look like a Goodreads export: it needs Title and Author columns."
  end
end
