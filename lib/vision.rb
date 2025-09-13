# frozen_string_literal: true

require "logger"

module Vision
  autoload :VERSION, "vision/version"
  autoload :Config, "vision/config"
  autoload :Utils, "vision/utils"
  autoload :Pipeline, "vision/pipeline"
  autoload :Sync, "vision/sync"
  autoload :VectorRecord, "vision/vector_record"

  module Loaders
    autoload :FileSystemLoader, "vision/loaders/file_system_loader"
  end

  module Chunkers
    autoload :OverlapChunker, "vision/chunkers/overlap_chunker"
  end

  module Embedders
    autoload :Base, "vision/embedders/base"
    autoload :RandomEmbedder, "vision/embedders/random_embedder"
    autoload :OpenAIEmbedder, "vision/embedders/openai_embedder"
  end

  module Stores
    autoload :Base, "vision/stores/base"
    autoload :MemoryStore, "vision/stores/memory_store"
    autoload :PgvectorStore, "vision/stores/pgvector_store"
  end

  module Rails
    autoload :Engine, "vision/rails/engine"
  end

  class << self
    def configure
      yield config
    end

    def config
      @config ||= Config.new
    end

    def logger
      config.logger
    end

    # Convenience search using configured store and embedder
    def search(query, k: 5, metric: :cosine)
      embedder = config.embedder || raise("No embedder configured")
      store = config.store || raise("No store configured")
      vector = embedder.embed([query]).first
      store.similarity_search(vector, k: k, metric: metric)
    end
  end
end
