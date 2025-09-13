# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name          = "vision"
  spec.version       = "0.1.0"
  spec.authors       = ["Your Name"]
  spec.email         = ["you@example.com"]

  spec.summary       = "Load, chunk, embed, and store text with pgvector + Rails integration"
  spec.description   = "Vision provides loaders, chunkers, embedders, vector stores (pgvector), ingestion pipelines, similarity search, Rails integration, and a CLI."
  spec.homepage      = "https://example.com/vision"
  spec.license       = "MIT"

  spec.required_ruby_version = Gem::Requirement.new(">= 2.7")

  spec.metadata["source_code_uri"] = "https://example.com/vision"
  spec.metadata["changelog_uri"] = "https://example.com/vision/CHANGELOG.md"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["lib/**/*", "exe/*", "README.md", "LICENSE.txt"]
  end

  spec.bindir = "exe"
  spec.executables = %w[vision]
  spec.require_paths = ["lib"]

  spec.add_dependency "thor"
  spec.add_dependency "pg"
  spec.add_dependency "pgvector"
  spec.add_dependency "activerecord", ">= 6.1"
  spec.add_dependency "railties", ">= 6.1"

  spec.add_development_dependency "rake"
  spec.add_development_dependency "rspec"
end
