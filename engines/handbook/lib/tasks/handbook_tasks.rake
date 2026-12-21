namespace :handbook do
  desc "Load help content from db/help/*.yml (DIR= to change). OVERWRITE=1 replaces records that differ."
  task import: :environment do
    importer = Handbook::Importer.new(ENV.fetch("DIR") { Rails.root.join("db/help") }, overwrite: ENV["OVERWRITE"] == "1").call
    counts = importer.counts
    puts "Help: #{%i[created updated unchanged differs deleted].map { "#{counts[it]} #{it}" }.join(", ")}."
    {
      created: "Created:",
      updated: "Replaced from the files:",
      differs: "Left as they are, since they differ from the files (OVERWRITE=1 replaces them):",
      deleted: "Not recreated, since they were deleted in the app:"
    }.each do |outcome, heading|
      labels = importer.labels(outcome)
      next if labels.empty?

      puts heading
      labels.each { puts "  #{it}" }
    end
  end
end

namespace :handbook do
  desc "Rebuild every help page's helpful and unhelpful counts from its votes"
  task recount_votes: :environment do
    Handbook::Page.find_each(&:recount_votes!)
    puts "Recounted votes on #{Handbook::Page.count} help pages."
  end
end
