# frozen_string_literal: true

require "active_record"
require "pgvector"
require "pgvector/activerecord"

module Vision
  module CLI_Support
    module PG
      module_function

      # Establish connection and ensure required schema (extension + table)
      # db_url: postgres connection URL string
      # dims: vector length to create when creating table
      def ensure_connection_and_schema!(db_url:, dims: 384)
        Vision.logger.info("Connecting to Postgres")
        ActiveRecord::Base.establish_connection(db_url)
        conn = ActiveRecord::Base.connection

        ensure_extension!(conn)
        ensure_table!(conn, dims: dims)
      end

      def ensure_extension!(conn)
        conn.execute("CREATE EXTENSION IF NOT EXISTS vector")
      rescue => e
        Vision.logger.warn("Could not ensure pgvector extension: #{e.class}: #{e.message}")
        raise
      end

      def ensure_table!(conn, dims: 384)
        return if conn.data_source_exists?(:vision_vectors)

        Vision.logger.info("Creating table vision_vectors (dims=#{dims})")
        ActiveRecord::Schema.define do
          create_table :vision_vectors do |t|
            t.text :content
            t.jsonb :metadata, null: false, default: {}
            t.vector :embedding, limit: dims
            t.timestamps
          end
          add_index :vision_vectors, :metadata, using: :gin
        end
        # Expression index on metadata->>'path' for fast lookups
        conn.execute("CREATE INDEX IF NOT EXISTS index_vision_vectors_on_path_text ON vision_vectors ((metadata ->> 'path'))")
      end
    end
  end
end
