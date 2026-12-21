require "yaml"

module Handbook
  # Loads help content from YAML, one file per section, read in file-name order:
  #
  #   title: Getting started
  #   roles: []            # optional; empty means everyone
  #   pages:
  #     - title: Signing in
  #       entries:
  #         - title: How to sign in
  #           body: Choose **Sign In**.   # Markdown, see Handbook::Markdown
  #
  # Records match by title within their parent. Missing ones are created, in file order;
  # nothing is deleted. One that differs (roles or body) is left alone and reported, since
  # it may have been edited in the app, unless overwrite is set.
  class Importer
    class InvalidFile < StandardError; end

    SECTION_KEYS = %w[title roles pages].freeze
    PAGE_KEYS = %w[title roles entries].freeze
    ENTRY_KEYS = %w[title body].freeze

    attr_reader :counts, :differences

    def initialize(dir, overwrite: false)
      @dir = dir.to_s
      @overwrite = overwrite
      @counts = Hash.new(0)
      @differences = []
    end

    def call
      files = Dir[File.join(@dir, "*.yml")].sort
      raise InvalidFile, "No help files (*.yml) in #{@dir}" if files.empty?

      ActiveRecord::Base.transaction do
        files.each { |file| import_section(file, YAML.safe_load_file(file)) }
      end
      self
    end

    private

    def import_section(file, data)
      data = fields(file, data, SECTION_KEYS, "section")
      section = Section.find_or_initialize_by(title: data["title"])
      apply(section, {roles: Array(data["roles"])}, data["title"])
      Array(data["pages"]).each { import_page(file, section, it) }
    end

    def import_page(file, section, data)
      data = fields(file, data, PAGE_KEYS, "page")
      page = section.pages.find_or_initialize_by(title: data["title"])
      apply(page, {roles: Array(data["roles"])}, "#{section.title} > #{page.title}")
      Array(data["entries"]).each { import_entry(file, page, it) }
    end

    def import_entry(file, page, data)
      data = fields(file, data, ENTRY_KEYS, "entry")
      entry = page.entries.find_or_initialize_by(title: data["title"])
      html = Markdown.to_html(data["body"])
      apply(entry, {body: html}, "#{page.section.title} > #{page.title} > #{entry.title}")
    rescue Markdown::Unsupported => error
      raise InvalidFile, "#{file}: #{data["title"]}: #{error.message}"
    end

    def apply(record, attributes, label)
      if record.new_record?
        record.update!(attributes)
        @counts[:created] += 1
      elsif same?(record, attributes)
        @counts[:unchanged] += 1
      elsif @overwrite
        record.update!(attributes)
        @counts[:updated] += 1
      else
        @counts[:differs] += 1
        @differences << label
      end
    end

    # Bodies compare as Action Text stores them, so formatting-only HTML differences don't count
    def same?(record, attributes)
      attributes.all? do |name, value|
        case name
        when :roles then record.roles.sort == value.map(&:to_s).sort
        when :body then record.rich_text_body&.body&.to_html.to_s == ActionText::Content.new(value).to_html
        end
      end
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
