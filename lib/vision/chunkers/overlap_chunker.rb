# frozen_string_literal: true

module Vision
  module Chunkers
    class OverlapChunker
      attr_reader :max_chars, :overlap

      def initialize(max_chars: 1000, overlap: 100)
        @max_chars = max_chars
        @overlap = overlap
      end

      # Returns array of {content:, metadata:}
      def chunk(doc)
        text = doc[:content].to_s
        meta = doc[:metadata] || {}
        return [] if text.empty?

        chunks = []
        start = 0
        while start < text.length
          stop = [start + @max_chars, text.length].min
          slice = text[start...stop]
          chunks << { content: slice, metadata: meta.merge(offset: start, length: slice.length) }
          break if stop >= text.length
          start = [stop - @overlap, stop].max
        end
        chunks
      end
    end
  end
end
