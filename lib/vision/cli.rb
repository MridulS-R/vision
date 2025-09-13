# frozen_string_literal: true

require "thor"

module Vision
  class CLI < Thor
    desc "ingest", "Ingest files from a folder into the store (optionally connect to Postgres)"
    method_option :path, aliases: "-p", type: :array, required: true, desc: "Paths to files or directories"
    method_option :folder, type: :string, desc: "Alias for --path with a single folder"
    method_option :database_url, aliases: "-d", type: :string, desc: "Postgres DATABASE_URL to use for pgvector store"
    method_option :use_pg, type: :boolean, default: false, desc: "Use pgvector store (falls back to ENV[DATABASE_URL] if --database_url not provided)"
    method_option :dims, type: :numeric, desc: "Embedding dimensions to use"
    def ingest
      Vision.logger.info("Starting ingest")

      # Resolve input paths
      input_paths = if options[:folder]
        [options[:folder]]
      else
        options[:path]
      end

      # Optionally set dims
      if options[:dims]
        Vision.config.dims = options[:dims].to_i
      end

      # Ensure embedder and chunker defaults
      Vision.config.embedder ||= Vision::Embedders::RandomEmbedder.new(dims: Vision.config.dims)
      Vision.config.chunker ||= Vision::Chunkers::OverlapChunker.new

      # Optional Postgres setup
      if options[:use_pg] || options[:database_url]
        require "vision/cli_support/pg"
        db_url = options[:database_url] || ENV["DATABASE_URL"]
        unless db_url
          raise ArgumentError, "--use_pg specified but no --database_url and no ENV[DATABASE_URL]"
        end
        Vision::CLI_Support::PG.ensure_connection_and_schema!(db_url: db_url, dims: Vision.config.dims)
        Vision.config.store = Vision::Stores::PgvectorStore.new(model: Vision::VectorRecord, dims: Vision.config.dims)
      end

      pipeline = Vision::Pipeline.new
      count = pipeline.ingest(paths: input_paths)
      puts "Ingested #{count} chunks"
    end

    desc "sync", "Sync a folder into the store (only reindex changed files when using pgvector)"
    method_option :folder, type: :string, required: true, desc: "Folder path to sync"
    method_option :database_url, aliases: "-d", type: :string, desc: "Postgres DATABASE_URL to use for pgvector store"
    method_option :use_pg, type: :boolean, default: false, desc: "Use pgvector store (falls back to ENV[DATABASE_URL] if --database_url not provided)"
    method_option :dims, type: :numeric, desc: "Embedding dimensions to use"
    def sync
      Vision.logger.info("Starting sync")

      if options[:dims]
        Vision.config.dims = options[:dims].to_i
      end
      Vision.config.embedder ||= Vision::Embedders::RandomEmbedder.new(dims: Vision.config.dims)
      Vision.config.chunker ||= Vision::Chunkers::OverlapChunker.new

      if options[:use_pg] || options[:database_url]
        require "vision/cli_support/pg"
        db_url = options[:database_url] || ENV["DATABASE_URL"]
        unless db_url
          raise ArgumentError, "--use_pg specified but no --database_url and no ENV[DATABASE_URL]"
        end
        Vision::CLI_Support::PG.ensure_connection_and_schema!(db_url: db_url, dims: Vision.config.dims)
        Vision.config.store = Vision::Stores::PgvectorStore.new(model: Vision::VectorRecord, dims: Vision.config.dims)
      end

      syncer = Vision::Sync.new
      syncer.sync_folder(options[:folder])
      puts "Sync complete"
    end

    desc "prune", "Remove DB rows for files missing from a folder (pgvector only)"
    method_option :folder, type: :string, required: true, desc: "Folder path to prune"
    method_option :database_url, aliases: "-d", type: :string, desc: "Postgres DATABASE_URL to use"
    def prune
      db_url = options[:database_url] || ENV["DATABASE_URL"]
      unless db_url
        raise ArgumentError, "prune requires --database_url or ENV[DATABASE_URL]"
      end
      require "vision/cli_support/pg"
      Vision::CLI_Support::PG.ensure_connection_and_schema!(db_url: db_url, dims: Vision.config.dims)

      Vision.config.store = Vision::Stores::PgvectorStore.new(model: Vision::VectorRecord, dims: Vision.config.dims)
      syncer = Vision::Sync.new
      res = syncer.prune_folder(options[:folder])
      puts "Pruned: #{res[:deleted]} rows (scanned #{res[:scanned_rows]})"
    end

    desc "search", "Search similar chunks"
    method_option :query, aliases: "-q", type: :string, required: true, desc: "Query text"
    method_option :k, aliases: "-k", type: :numeric, default: 5, desc: "Top-k results"
    method_option :metric, type: :string, default: "cosine", enum: %w[cosine l2 dot]
    def search
      results = Vision.search(options[:query], k: options[:k].to_i, metric: options[:metric].to_sym)
      results.each_with_index do |r, i|
        puts sprintf("%2d. score=%0.4f %s", i + 1, r[:score], (r[:metadata] || {}).inspect)
      end
    end

    desc "info", "Show configuration"
    def info
      c = Vision.config
      puts "dims:        #{c.dims}"
      puts "embedder:    #{c.embedder&.class || 'nil'}"
      puts "chunker:     #{c.chunker&.class || 'nil'}"
      puts "store:       #{c.store&.class || 'nil'}"
      puts "batch_size:  #{c.batch_size}"
      puts "max_retries: #{c.max_retries}"
      puts "backoff:     #{c.retry_backoff}"
    end
  end
end
