class CreateVisionVectors < ActiveRecord::Migration[7.0]
  def change
    enable_extension "vector" unless extension_enabled?("vector")

    create_table :vision_vectors do |t|
      t.text :content
      t.jsonb :metadata, null: false, default: {}
      t.vector :embedding, limit: (Vision.config.dims || 384)
      t.timestamps
    end

    add_index :vision_vectors, :metadata, using: :gin
    # Speed up lookups by metadata->>'path' used in sync/prune
    execute "CREATE INDEX IF NOT EXISTS index_vision_vectors_on_path_text ON vision_vectors ((metadata ->> 'path'))"
    # Optional: ivfflat index for cosine distance
    # Recommended after loading data, then ANALYZE vision_vectors;
    # Choose operator class per metric: vector_cosine_ops | vector_l2_ops | vector_ip_ops
    # execute "CREATE INDEX index_vision_vectors_on_embedding ON vision_vectors USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);"
  end
end
