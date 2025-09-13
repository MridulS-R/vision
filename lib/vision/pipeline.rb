# frozen_string_literal: true

module Vision
  class Pipeline
    def initialize(loader: nil, chunker: nil, embedder: nil, store: nil)
      @loader = loader
      @chunker = chunker || Vision.config.chunker
      @embedder = embedder || Vision.config.embedder
      @store = store || Vision.config.store
      @batch_size = Vision.config.batch_size
      @max_retries = Vision.config.max_retries
      @retry_backoff = Vision.config.retry_backoff
    end

    # Simple ingest: pass paths for FileSystemLoader
    def ingest(paths:)
      loader = @loader || Loaders::FileSystemLoader.new(paths: paths)
      docs = loader.load
      chunks = docs.flat_map do |d|
        meta = (d[:metadata] || {})
        file_hash = Vision::Utils.sha256(d[:content].to_s)
        doc_with_hash = { content: d[:content], metadata: meta.merge(file_hash: file_hash) }
        @chunker.chunk(doc_with_hash)
      end
      Vision.logger.info("Loaded #{docs.size} docs → #{chunks.size} chunks")

      texts = chunks.map { |c| c[:content] }
      vectors = batched_embed(texts)
      records = chunks.each_with_index.map do |c, i|
        { content: c[:content], metadata: c[:metadata], vector: vectors[i] }
      end
      @store.add(records)
      Vision.logger.info("Stored #{records.size} vectors")
      records.size
    end

    private

    def batched_embed(texts)
      out = []
      texts.each_slice(@batch_size) do |batch|
        Vision.logger.debug("Embedding batch size=#{batch.size}")
        vectors = Utils.with_retries(max_retries: @max_retries, backoff: @retry_backoff) do
          @embedder.embed(batch)
        end
        out.concat(vectors)
      end
      out
    end
  end
end
