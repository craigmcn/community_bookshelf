require "csv"

# Turns a Goodreads "Export Library" CSV into Readings, matching Books by ISBN or title+author
# (preferring one already on the member's shelf) before creating one. A book already on the shelf
# (an active Reading) is skipped, so re-uploading is a no-op, while one soft-deleted from it is
# imported afresh.
class GoodreadsImport
  Result = Struct.new(:imported_count, :skipped_count)

  class UnrecognizedFile < StandardError; end
  class TooManyRows < StandardError; end
  class AlreadyRunning < StandardError; end

  # The import runs inside the request (a few ms a row), so this keeps it under the proxy's ~30s
  # timeout. Re-uploading skips rows already imported, so a bigger library can go in parts.
  MAX_ROWS = 3_000
  BATCH_SIZE = 50
  # Namespaces the per-user advisory lock (the other key is the user id)
  LOCK_KEY = 4_279

  SHELF_STATUS = {
    "read" => "finished",
    "currently-reading" => "reading",
    "to-read" => "want_to_read"
  }.freeze

  REQUIRED_HEADERS = %w[Title Author].freeze

  # books.page_count is a 4-byte integer, and a bigger value raises on save instead of failing validation
  MAX_PAGE_COUNT = 2**31 - 1

  ISBN_FORMAT = /\A(\d{9}[\dX]|\d{13})\z/
  DATE_FORMAT = %r{\A(\d{4})[/-](\d{1,2})[/-](\d{1,2})\z}

  def initialize(user, csv_content)
    @user = user
    @csv_content = csv_content
  end

  def call
    imported = 0
    skipped = 0

    content = normalize_encoding(@csv_content)
    # Excel's "Unicode Text" (the UTF-16 save) is tab-delimited
    col_sep = (content[/\A[^\n]*/].include?("\t") && !content[/\A[^\n]*/].include?(",")) ? "\t" : ","
    rows = CSV.parse(content, headers: true, liberal_parsing: true, col_sep: col_sep, skip_blanks: true)
    raise UnrecognizedFile unless (REQUIRED_HEADERS - rows.headers).empty?
    raise TooManyRows if rows.size > MAX_ROWS

    with_import_lock do
      # Loaded once rather than queried per row, which is why two imports for one member can't
      # overlap. Default scope: a soft-deleted Reading doesn't count as "already on your shelf".
      @shelved_book_ids = user.readings.pluck(:book_id).to_set

      # One commit per batch instead of per row, since each commit waits on a disk flush. Rows
      # keep their own savepoints, and a batch stays under Postgres' 64-subtransaction cache.
      # An unexpected error loses only its own batch: earlier ones stay, and a re-upload skips them.
      rows.each_slice(BATCH_SIZE) do |batch|
        Book.transaction do
          batch.each do |row|
            if import_row(row)
              imported += 1
            else
              skipped += 1
            end
          end
        end
      end
    end
    award_badges if imported.positive?

    Result.new(imported_count: imported, skipped_count: skipped)
  end

  private

  attr_reader :user

  # A session lock rather than a row lock, since it has to outlast each batch's transaction.
  def with_import_lock
    connection = Book.connection
    key = [LOCK_KEY, user.id % 2**31]
    raise AlreadyRunning unless connection.select_value(Book.sanitize_sql_array(["SELECT pg_try_advisory_lock(?, ?)", *key]))

    begin
      yield
    ensure
      connection.select_value(Book.sanitize_sql_array(["SELECT pg_advisory_unlock(?, ?)", *key]))
    end
  end

  # Every batch has committed by now, so a badge failure mustn't turn the import into a 500;
  # the next reading the member saves awards them instead.
  def award_badges
    user.award_badges!
  rescue => error
    Rails.error.report(error, handled: true)
  end

  # A savepoint per row: a row that fails or raises takes its new catalog Book with it, and
  # the rest of the file still imports instead of stopping at a 500 with half of it saved.
  def import_row(row)
    Book.transaction(requires_new: true) do
      book = find_or_create_book(row)
      next false if book.nil? || @shelved_book_ids.include?(book.id)

      reading = Reading.new(user: user, book: book)
      apply_row(reading, row)
      reading.save || raise(ActiveRecord::Rollback)
      @shelved_book_ids << book.id
      true
    end
  rescue ActiveRecord::ActiveRecordError, RangeError => error # RangeError covers ActiveModel's
    Rails.logger.warn("GoodreadsImport: skipped a row after #{error.class}")
    false
  end

  # Uploads arrive as binary. Excel saves "Unicode Text" as UTF-16 with a BOM and plain CSV as
  # Windows-1252, so decode those rather than scrub them into garbage titles in the shared catalog.
  # A file that's UTF-8 apart from a stray byte stays UTF-8, or its other accents would be garbled.
  def normalize_encoding(content)
    content = content.b
    text = if content.start_with?("\xFF\xFE".b) || content.start_with?("\xFE\xFF".b)
      encoding = content.start_with?("\xFF\xFE".b) ? Encoding::UTF_16LE : Encoding::UTF_16BE
      content.byteslice(2..).force_encoding(encoding).encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    else
      content = content.byteslice(3..) if content.start_with?("\xEF\xBB\xBF".b)
      utf8 = content.dup.force_encoding(Encoding::UTF_8)
      scrubbed = utf8.scrub
      if utf8.valid_encoding? || scrubbed.match?(/[^\x00-\x7F\uFFFD]/)
        scrubbed
      else
        content.force_encoding(Encoding::WINDOWS_1252).encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
      end
    end

    # NULs in the header mean BOM-less UTF-16; anywhere else Postgres can't store them, and
    # NullByteGuard skips uploaded files, so they're stripped here.
    raise UnrecognizedFile if text[/\A[^\n]*/].include?("\0")
    text.delete("\0")
  end

  def find_or_create_book(row)
    title = row["Title"].to_s.strip
    author = row["Author"].to_s.strip
    return nil if title.blank? || author.blank?

    isbns = [clean_isbn(row["ISBN13"]), clean_isbn(row["ISBN"])].compact
    # lower() on both sides: Ruby's downcase and Postgres' lower() disagree on e.g. "İ"
    candidates = Book.where(isbn: isbns)
      .or(Book.where("lower(title) = lower(?) AND lower(author) = lower(?)", title, author))
      .order(:id).to_a
    # A shelved candidate first: a duplicate catalog row, or another copy holding the ISBN,
    # would otherwise match a book the member hasn't shelved and import it a second time.
    book = candidates.find { @shelved_book_ids.include?(it.id) } ||
      candidates.find { isbns.include?(it.isbn) } || candidates.first
    return book if book

    book = Book.new(title: title, author: author, isbn: isbns.first, page_count: parse_page_count(row["Number of Pages"]), added_by: user)
    book.save ? book : nil
  end

  # Goodreads wraps ISBNs as ="..."; Excel re-saves can leave "9.78074E+12" or "N/A",
  # which would otherwise match every other book sharing the same junk value.
  def clean_isbn(raw)
    isbn = raw.to_s.delete('-=" ').upcase
    isbn if isbn.match?(ISBN_FORMAT)
  end

  def parse_page_count(raw)
    pages = raw.to_s.strip.to_i
    pages.between?(1, MAX_PAGE_COUNT) ? pages : nil
  end

  def apply_row(reading, row)
    reading.skip_activity_logging = true
    reading.skip_badge_awarding = true
    reading.status = SHELF_STATUS.fetch(row["Exclusive Shelf"].to_s.strip, "want_to_read")

    my_rating = row["My Rating"].to_s.strip.to_i
    reading.rating = my_rating if my_rating.between?(1, 5)

    # Goodreads exports line breaks in reviews as literal <br/> tags
    reading.review = row["My Review"].to_s.gsub(%r{<br\s*/?>}i, "\n").presence
    reading.finished_on = parse_date(row["Date Read"])
  end

  # Goodreads writes YYYY/MM/DD. Date.parse would also accept "5/12/23" or "maybe" and
  # record a confidently wrong date, so anything else is left blank.
  def parse_date(raw)
    year, month, day = raw.to_s.strip.match(DATE_FORMAT)&.captures&.map(&:to_i)
    Date.new(year, month, day) if year&.between?(1, 9999) # Postgres has no year 0
  rescue Date::Error
    nil
  end
end
