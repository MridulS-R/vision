# frozen_string_literal: true

module Vision
  module Stores
    class Base
      attr_reader :dims

      def initialize(dims: Vision.config.dims)
        @dims = dims
      end

      # records: array of {content:, metadata:, vector:}
      def add(records)
        raise NotImplementedError
      end

      # vector: array of floats; returns array of {content:, metadata:, score:}
      def similarity_search(vector, k: 5, metric: :cosine)
        raise NotImplementedError
      end
    end
  end
end
