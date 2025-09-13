source "https://rubygems.org"

gemspec

group :development, :test do
  gem "rake"
  gem "rspec", require: false
end

group :cli do
  gem "thor"
end

group :rails do
  gem "railties", ">= 6.1"
  gem "activerecord", ">= 6.1"
  gem "pg"
  gem "pgvector"
end

group :embeddings do
  gem "openai", require: false
end

