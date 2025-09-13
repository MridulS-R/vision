# frozen_string_literal: true

require "active_record"
require_relative "base"

module Vision
  module Stores
    # ActiveRecord-backed pgvector store
    class PgvectorStore < Base
      def initialize(model: Vision::VectorRecord, dims: Vision.config.dims)
        super(dims: dims)
        @model = model
      end

      def add(records)
        records.each do |r|
          @model.create!(
            content: r[:content],
            metadata: r[:metadata] || {},
            embedding: r[:vector]
          )
        end
        true
      end

      # metric: :cosine, :l2, :dot
      def similarity_search(vector, k: 5, metric: :cosine)
        operator = case metric
                   when :cosine then "<=>" # smaller is more similar in pgvector cosine distance
                   when :l2 then "<->"
                   when :dot then "<#>" # negative inner product
                   else "<=>"
                   end

        rel = @model.select("id, content, metadata, embedding, (embedding #{operator} array[?]::vector) AS distance", vector)
                     .order(Arel.sql("distance ASC")).limit(k)

        rel.map do |row|
          score = case metric
                  when :dot then -row[:distance].to_f
                  else -row[:distance].to_f # convert distance to descending score
                  end
          { content: row.content, metadata: row.metadata || {}, score: score }
        end
      end
    end
  end
end
