# frozen_string_literal: true

require "active_record"

module Vision
  class VectorRecord < ActiveRecord::Base
    self.table_name = "vision_vectors"

    # Similarity helpers for pgvector backed columns
    scope :order_by_cosine, ->(vector) {
      select("#{table_name}.*, (embedding <=> array[?]::vector) AS distance", vector)
        .order(Arel.sql("distance ASC"))
    }

    scope :order_by_l2, ->(vector) {
      select("#{table_name}.*, (embedding <-> array[?]::vector) AS distance", vector)
        .order(Arel.sql("distance ASC"))
    }

    scope :order_by_dot, ->(vector) {
      select("#{table_name}.*, (embedding <#> array[?]::vector) AS distance", vector)
        .order(Arel.sql("distance ASC"))
    }
  end
end
