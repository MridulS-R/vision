#!/usr/bin/env ruby
# frozen_string_literal: true

begin
  require "bundler/setup"
rescue LoadError
end

$LOAD_PATH.unshift File.expand_path("lib", __dir__)

require "active_record"
require "pg"
require "pgvector"
require "pgvector/activerecord"
require "vision"

# Config via DATABASE_URL or PG* env vars
db_url = ENV["DATABASE_URL"]
conn_hash = if db_url
  db_url
else
  {
    adapter: "postgresql",
    host: ENV.fetch("PGHOST", "localhost"),
    port: ENV.fetch("PGPORT", 5432),
    user: ENV.fetch("PGUSER", ENV["USER"]),
    password: ENV["PGPASSWORD"],
    database: ENV.fetch("PGDATABASE", "vision_dev"),
  }
end

puts "Connecting to Postgres..."
ActiveRecord::Base.establish_connection(conn_hash)
conn = ActiveRecord::Base.connection

puts "Ensuring pgvector extension..."
conn.execute("CREATE EXTENSION IF NOT EXISTS vector")

unless conn.data_source_exists?(:vision_vectors)
  puts "Creating table vision_vectors..."
  ActiveRecord::Schema.define do
    create_table :vision_vectors do |t|
      t.text :content
      t.jsonb :metadata, null: false, default: {}
      t.vector :embedding, limit: 64
      t.timestamps
    end
    add_index :vision_vectors, :metadata, using: :gin
  end
else
  puts "Table vision_vectors already exists"
end

# Configure Vision to use pgvector store
Vision.configure do |c|
  c.dims = 64
  c.embedder = Vision::Embedders::RandomEmbedder.new(dims: c.dims, seed: 7)
  c.chunker = Vision::Chunkers::OverlapChunker.new(max_chars: 80, overlap: 20)
  c.store = Vision::Stores::PgvectorStore.new(model: Vision::VectorRecord, dims: c.dims)
  c.logger.level = Logger::INFO
end

require "fileutils"
root = File.expand_path("tmp/pg_smoke", __dir__)
FileUtils.mkdir_p(root)
File.write(File.join(root, "doc.txt"), <<~TEXT)
  Postgres-backed smoke test for Vision with pgvector.
  This text should be chunked, embedded, and stored in the database.
  Searching for related terms returns chunks by cosine similarity.
TEXT

pipeline = Vision::Pipeline.new
count = pipeline.ingest(paths: [root])
puts "Ingested chunks: #{count}"

results = Vision.search("database chunks similarity", k: 3)
puts "Top results:"
results.each_with_index do |r, i|
  puts sprintf("%2d. score=%0.4f meta=%s content=%.60s", i + 1, r[:score], (r[:metadata] || {}).inspect, r[:content])
end

