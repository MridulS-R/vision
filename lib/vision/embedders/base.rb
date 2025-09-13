# frozen_string_literal: true

module Vision
  module Embedders
    class Base
      def initialize(dims: Vision.config.dims)
        @dims = dims
      end

      def dims
        @dims
      end

      # texts: array of strings
      # return: array of vectors (array of floats)
      def embed(texts)
        raise NotImplementedError
      end
    end
  end
end
