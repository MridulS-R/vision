# frozen_string_literal: true

module Vision
  class Sync
    def initialize(chunker: nil, embedder: nil, store: nil)
      @chunker = chunker || Vision.config.chunker
      @embedder = embedder || Vision.config.embedder
      @store = store || Vision.config.store
      @batch_size = Vision.config.batch_size
      @max_retries = Vision.config.max_retries
      @retry_backoff = Vision.config.retry_backoff
    end

    # Sync a folder of files into the configured store
    # Only re-index files whose content hash changed (pgvector only; memory store always replaces in-process)
    def sync_folder(path)
      loader = Vision::Loaders::FileSystemLoader.new(paths: [path])
      docs = loader.load

      docs.each do |doc|
        file_path = (doc[:metadata] || {})[:path] || (doc[:metadata] || {})["path"]
        content = doc[:content].to_s
        file_hash = Vision::Utils.sha256(content)

        if using_pg?
          existing = Vision::VectorRecord.where("metadata ->> 'path' = ?", file_path)
          # If any row has a different hash, we need to refresh; if none exist, we index
          if existing.exists?
            same = existing.pluck(:metadata).all? { |m| (m || {})["file_hash"] == file_hash }
            if same
              Vision.logger.info("Unchanged, skip: #{file_path}")
              next
            else
              Vision.logger.info("Changed, reindex: #{file_path}")
              existing.delete_all
            end
          else
            Vision.logger.info("New, index: #{file_path}")
          end
        else
          # Memory store: remove any prior entries by path (best effort)
          if @store.respond_to?(:delete_by_path)
            removed = @store.delete_by_path(file_path)
            Vision.logger.debug("Removed #{removed} in-memory records for #{file_path}") if removed > 0
          end
        end

        chunks = @chunker.chunk(doc)
        texts = chunks.map { |c| c[:content] }
        vectors = batched_embed(texts)
        records = chunks.each_with_index.map do |c, i|
          meta = (c[:metadata] || {}).merge(file_hash: file_hash)
          { content: c[:content], metadata: meta, vector: vectors[i] }
        end
        @store.add(records)
      end

      true
    end

    # Remove DB rows for files under folder that no longer exist on disk
    # Only applicable when using pgvector store
    def prune_folder(path)
      unless using_pg?
        Vision.logger.warn("Prune is only applicable with pgvector store; skipping")
        return { deleted: 0 }
      end

      folder = File.expand_path(path)
      # Build set of current disk paths (realpaths) with allowed extensions
      allowed = Vision::Loaders::FileSystemLoader::DEFAULT_EXTS
      disk_paths = Dir.exist?(folder) ? Dir.glob(File.join(folder, "**", "*"))
        .select { |p| File.file?(p) && allowed.include?(File.extname(p).downcase) }
        .map { |p| File.expand_path(p) }
        .to_set : Set.new

      # Fetch DB rows under folder prefix
      rows = Vision::VectorRecord
               .where("metadata ->> 'path' LIKE ?", "#{folder}%")
               .pluck(:id, :metadata)

      db_paths = rows.map { |(_id, m)| (m || {})["path"] }.compact
      missing = db_paths.uniq - disk_paths.to_a

      deleted = 0
      unless missing.empty?
        deleted = Vision::VectorRecord.where("metadata ->> 'path' IN (?)", missing).delete_all
      end

      { deleted: deleted, scanned_rows: rows.size, folder: folder }
    end

    private

    def using_pg?
      @store.is_a?(Vision::Stores::PgvectorStore)
    end

    def batched_embed(texts)
      out = []
      texts.each_slice(@batch_size) do |batch|
        Vision.logger.debug("Embedding batch size=#{batch.size}")
        vectors = Vision::Utils.with_retries(max_retries: @max_retries, backoff: @retry_backoff) do
          @embedder.embed(batch)
        end
        out.concat(vectors)
      end
      out
    end
  end
end
