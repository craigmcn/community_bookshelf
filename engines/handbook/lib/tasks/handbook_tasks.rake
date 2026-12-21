namespace :handbook do
  desc "Load help content from db/help/*.yml (DIR= to change). OVERWRITE=1 replaces records that differ."
  task import: :environment do
    importer = Handbook::Importer.new(ENV.fetch("DIR") { Rails.root.join("db/help") }, overwrite: ENV["OVERWRITE"] == "1").call
    counts = importer.counts
    puts "Help: #{counts[:created]} created, #{counts[:updated]} updated, #{counts[:unchanged]} unchanged, #{counts[:differs]} differ."
    if importer.differences.any?
      puts "Left as they are, since they differ from the files (OVERWRITE=1 replaces them):"
      importer.differences.each { puts "  #{it}" }
    end
  end
end
