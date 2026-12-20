require_relative "lib/handbook/version"

Gem::Specification.new do |spec|
  spec.name = "handbook"
  spec.version = Handbook::VERSION
  spec.authors = ["Craig McNaughton"]
  spec.summary = "Role-aware, in-app help pages for Rails apps"
  spec.description = "A mountable engine for help pages and entries, mapped to app pages and filtered by the host app's roles."
  spec.homepage = "https://github.com/craigmcn/community_bookshelf/tree/main/engines/handbook"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "Rakefile", "README.md"]
  end

  # Entries are Action Text bodies, so the host app needs Action Text and Active Storage installed.
  spec.add_dependency "actiontext", ">= 8.1"
  spec.add_dependency "activestorage", ">= 8.1"
  spec.add_dependency "railties", ">= 8.1"
end
