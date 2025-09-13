Vision.configure do |c|
  c.dims = 384
  # c.embedder = Vision::Embedders::OpenAIEmbedder.new(dims: c.dims, model: "text-embedding-3-small")
  c.embedder = Vision::Embedders::RandomEmbedder.new(dims: c.dims)
  c.chunker = Vision::Chunkers::OverlapChunker.new(max_chars: 1000, overlap: 100)
  c.store = Vision::Stores::PgvectorStore.new(dims: c.dims)
  c.logger.level = Logger::INFO
  c.batch_size = 64
  c.max_retries = 3
  c.retry_backoff = 0.5
end
