#!/usr/bin/env ruby
# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("lib", __dir__)
require "vision"
require "fileutils"

Vision.configure do |c|
  c.dims = 16
  c.embedder = Vision::Embedders::RandomEmbedder.new(dims: c.dims, seed: 42)
  c.chunker = Vision::Chunkers::OverlapChunker.new(max_chars: 50, overlap: 10)
  c.store = Vision::Stores::MemoryStore.new(dims: c.dims)
  c.logger.level = Logger::INFO
end

root = File.expand_path("tmp/smoke", __dir__)
FileUtils.mkdir_p(root)
File.write(File.join(root, "doc1.txt"), <<~TEXT)
  Hello world! This is a tiny test document.
  It mentions Ruby, vectors, and chunking. The pipeline should ingest it.
  Another line to ensure we have enough characters for chunking.
TEXT

pipeline = Vision::Pipeline.new
count = pipeline.ingest(paths: [root])
puts "Ingested chunks: #{count}"

results = Vision.search("ruby vectors", k: 3)
puts "Top results:"
results.each_with_index do |r, i|
  puts sprintf("%2d. score=%0.4f meta=%s content=%.40s", i + 1, r[:score], (r[:metadata] || {}).inspect, r[:content])
end

