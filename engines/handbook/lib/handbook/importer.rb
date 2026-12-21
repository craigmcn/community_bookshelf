require "yaml"

module Handbook
  # Loads help from YAML, one file per section (format in the README). Imports run on every
  # deploy, so a record is matched by its key, and one edited or deleted in the app stays that way.
  class Importer
    class InvalidFile < StandardError; end

    SECTION_KEYS = %w[key title roles pages].freeze
    PAGE_KEYS = %w[key title roles entries].freeze
    ENTRY_KEYS = %w[key title body].freeze

    attr_reader :counts, :log

    def initialize(dir, overwrite: false)
      @dir = dir.to_s
      @overwrite = overwrite
      @counts = Hash.new(0)
      @log = []
    end

    def call
      files = Dir[File.join(@dir, "*.yml")].sort
      raise InvalidFile, "No help files (*.yml) in #{@dir}" if files.empty?

      ActiveRecord::Base.transaction do
        files.each { |file| import_section(file, YAML.safe_load_file(file)) }
      end
      self
    end

    # Labels of the records with a given outcome (:created, :updated, :differs, :deleted)
    def labels(outcome) = @log.filter_map { |kind, label| label if kind == outcome }

    def differences = labels(:differs)

    private

    def import_section(file, data)
      data = fields(file, data, SECTION_KEYS, "section")
      key = key_for(nil, data)
      section = sync(key, data["title"], {title: data["title"], roles: Array(data["roles"])}) do
        Section.find_by(title: data["title"]) || Section.new
      end
      Array(data["pages"]).each { import_page(file, section, key, it) } if section
    end

    def import_page(file, section, section_key, data)
      data = fields(file, data, PAGE_KEYS, "page")
      key = key_for(section_key, data)
      page = sync(key, "#{section.title} > #{data["title"]}", {title: data["title"], roles: Array(data["roles"])}) do
        section.pages.find_by(title: data["title"]) || section.pages.build
      end
      Array(data["entries"]).each { import_entry(file, page, key, it) } if page
    end

    def import_entry(file, page, page_key, data)
      data = fields(file, data, ENTRY_KEYS, "entry")
      html = Markdown.to_html(data["body"])
      sync(key_for(page_key, data), "#{page.section.title} > #{page.title} > #{data["title"]}", {title: data["title"], body: html}) do
        page.entries.find_by(title: data["title"]) || page.entries.build
      end
    rescue Markdown::Unsupported => error
      raise InvalidFile, "#{file}: #{data["title"]}: #{error.message}"
    end

    # A key seen before finds its record, or none if the app deleted it. A new key adopts a
    # record with the same title (content loaded before keys existed) or builds one.
    def sync(key, label, attributes)
      import = Import.find_by(key: key)
      if import
        record = import.record
        unless record
          note(:deleted, label)
          return
        end

        compare(record, attributes, label)
      else
        record = yield
        if record.new_record?
          record.update!(attributes)
          note(:created, label)
        else
          compare(record, attributes, label)
        end
        Import.create!(key: key, record: record)
      end
      record
    end

    def compare(record, attributes, label)
      if same?(record, attributes)
        note(:unchanged, label)
      elsif @overwrite
        record.update!(attributes)
        note(:updated, label)
      else
        note(:differs, label)
      end
    end

    def note(outcome, label)
      @counts[outcome] += 1
      @log << [outcome, label]
    end

    # Bodies compare as Action Text stores them, so formatting-only HTML differences don't count
    def same?(record, attributes)
      attributes.all? do |name, value|
        case name
        when :title then record.title == value
        when :roles then record.roles.sort == value.map(&:to_s).sort
        when :body then record.rich_text_body&.body&.to_html.to_s == ActionText::Content.new(value).to_html
        end
      end
    end

    # A file's titles make the key unless it gives one, so renaming in the file needs key: to keep a match
    def key_for(parent_key, data)
      segment = data["key"].presence || data["title"].parameterize
      [parent_key, segment].compact.join("/")
    end

    def fields(file, data, allowed, kind)
      raise InvalidFile, "#{file}: each #{kind} must be a mapping" unless data.is_a?(Hash)

      unknown = data.keys - allowed
      raise InvalidFile, "#{file}: unknown #{kind} keys #{unknown.join(", ")} (allowed: #{allowed.join(", ")})" if unknown.any?
      raise InvalidFile, "#{file}: a #{kind} needs a title" if data["title"].to_s.strip.empty?

      data
    end
  end
end
