require "yaml"
require "digest"

module Handbook
  # Loads help from YAML, one file per section (format in the README). Imports run on every
  # deploy, so a record is matched by its key, and one edited or deleted in the app stays that way.
  class Importer
    class InvalidFile < StandardError; end

    SECTION_KEYS = %w[key title roles pages].freeze
    PAGE_KEYS = %w[key title roles contexts entries].freeze
    ENTRY_KEYS = %w[key title body].freeze

    attr_reader :counts, :log

    def initialize(dir, overwrite: false)
      @dir = dir.to_s
      @overwrite = overwrite
      @counts = Hash.new(0)
      @log = []
      @seen_keys = Set.new
    end

    def call
      files = Dir[File.join(@dir, "*.yml")].sort
      raise InvalidFile, "No help files (*.yml) in #{@dir}" if files.empty?

      ActiveRecord::Base.transaction do
        files.each { |file| import_section(file, YAML.safe_load_file(file)) }
      end
      self
    end

    # Labels of the records with a given outcome (:created, :updated, :unchanged, :differs, :deleted)
    def labels(outcome) = @log.filter_map { |kind, label| label if kind == outcome }

    def differences = labels(:differs)

    private

    def import_section(file, data)
      data = fields(file, data, SECTION_KEYS, "section")
      key = key_for(file, nil, data)
      section = sync(key, data["title"], {title: data["title"], roles: Array(data["roles"])}) do
        unclaimed(Section.all).find_by(title: data["title"]) || Section.new
      end
      Array(data["pages"]).each { import_page(file, section, key, it) } if section
    end

    def import_page(file, section, section_key, data)
      data = fields(file, data, PAGE_KEYS, "page")
      key = key_for(file, section_key, data)
      page = sync(key, "#{section.title} > #{data["title"]}", {title: data["title"], roles: Array(data["roles"])}) do
        unclaimed(section.pages).find_by(title: data["title"]) || section.pages.build
      end
      return unless page

      Array(data["entries"]).each { import_entry(file, page, key, it) }
      import_contexts(file, page, key, data.fetch("contexts", []))
    end

    # Each path's controller and action come from the host's routes; a host without HTML
    # routes (an API serving a SPA) stores the pattern alone and matches on that.
    def import_contexts(file, page, page_key, patterns)
      unless patterns.is_a?(Array) && patterns.all?(String)
        raise InvalidFile, "#{file}: #{page.title}: contexts must be a list of paths"
      end

      patterns.each do |pattern|
        path = RouteRecognizer.normalize(pattern)
        raise InvalidFile, "#{file}: #{page.title}: #{pattern.inspect} isn't a path" unless path

        route = RouteRecognizer.call(path)
        key = "#{page_key}/@#{path}"
        raise InvalidFile, "#{file}: duplicate context #{path} on #{page.title}" unless @seen_keys.add?(key)

        attributes = {pattern: path, controller_path: route&.controller_path, action_name: route&.action_name}
        sync(key, "#{page.section.title} > #{page.title} > #{path}", attributes) do
          unclaimed(page.contexts).find_by(pattern: path) || page.contexts.build
        end
      end
    end

    def import_entry(file, page, page_key, data)
      data = fields(file, data, ENTRY_KEYS, "entry")
      key = key_for(file, page_key, data)
      html = Markdown.to_html(data["body"])
      sync(key, "#{page.section.title} > #{page.title} > #{data["title"]}", {title: data["title"], body: html}) do
        unclaimed(page.entries).find_by(title: data["title"]) || page.entries.build
      end
    rescue Markdown::Unsupported => error
      raise InvalidFile, "#{file}: #{data["title"]}: #{error.message}"
    end

    # A known key finds its record, or none if the app deleted it. A new key adopts a record
    # with the same title (help loaded before keys existed) or builds one.
    def sync(key, label, attributes)
      import = Import.find_by(key: key)
      return adopt_or_create(key, label, attributes, yield) unless import

      record = import.record
      unless record
        note(:deleted, label)
        return
      end

      current = digest(state(record, attributes))
      wanted = digest(attributes)
      if current == wanted
        note(:unchanged, label)
      elsif current == import.digest || @overwrite
        # Untouched since the last import (or overwriting), so the file's change wins
        record.update!(attributes)
        note(:updated, label)
      else
        note(:differs, label)
        return record
      end
      import.update!(digest: wanted) if import.digest != wanted
      record
    end

    # An adopted record that differs has an unknown history, so it gets no digest and stays
    # "differs" until it matches the file or is overwritten.
    def adopt_or_create(key, label, attributes, record)
      if record.new_record?
        record.update!(attributes)
        note(:created, label)
      elsif digest(state(record, attributes)) == digest(attributes)
        note(:unchanged, label)
      elsif @overwrite
        record.update!(attributes)
        note(:updated, label)
      else
        note(:differs, label)
        Import.create!(key: key, record: record)
        return record
      end
      Import.create!(key: key, record: record, digest: digest(attributes))
      record
    end

    # Records no key owns yet, so adoption can't hand one record to two keys
    def unclaimed(scope)
      claimed = Import.where(record_type: scope.model.name).where.not(record_id: nil).select(:record_id)
      scope.where.not(id: claimed)
    end

    def note(outcome, label)
      @counts[outcome] += 1
      @log << [outcome, label]
    end

    # The record's values for the attributes the file sets, normalized the way they're stored
    def state(record, attributes)
      attributes.keys.index_with do |name|
        (name == :body) ? record.rich_text_body&.body&.to_html.to_s : record.public_send(name)
      end
    end

    def digest(values)
      normalized = values.map do |name, value|
        case name
        when :roles then [name, value.map(&:to_s).sort]
        when :body then [name, ActionText::Content.new(value.to_s).to_html]
        else [name, value]
        end
      end
      Digest::SHA256.hexdigest(normalized.to_json)
    end

    # A file's titles make the key unless it gives one, so renaming in the file needs key: to keep a match
    def key_for(file, parent_key, data)
      segment = data["key"].presence&.to_s || data["title"].parameterize
      raise InvalidFile, "#{file}: #{data["title"].inspect} makes an empty key; give it a key:" if segment.empty?

      key = [parent_key, segment].compact.join("/")
      raise InvalidFile, "#{file}: duplicate key #{key}; give one of them a key:" unless @seen_keys.add?(key)

      key
    end

    def fields(file, data, allowed, kind)
      raise InvalidFile, "#{file}: each #{kind} must be a mapping" unless data.is_a?(Hash)

      unknown = data.keys - allowed
      raise InvalidFile, "#{file}: unknown #{kind} keys #{unknown.join(", ")} (allowed: #{allowed.join(", ")})" if unknown.any?
      raise InvalidFile, "#{file}: a #{kind} needs a title, as text" unless data["title"].is_a?(String) && !data["title"].strip.empty?

      data
    end
  end
end
