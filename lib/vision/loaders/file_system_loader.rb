# frozen_string_literal: true

require "find"

module Vision
  module Loaders
    class FileSystemLoader
      DEFAULT_EXTS = %w[.txt .md .markdown].freeze

      def initialize(paths:, exts: DEFAULT_EXTS, follow_symlinks: false)
        @paths = Array(paths)
        @exts = exts
        @follow_symlinks = follow_symlinks
      end

      # Returns array of {content:, metadata:}
      def load
        out = []
        @paths.each do |path|
          if File.directory?(path)
            Find.find(path) do |p|
              if File.symlink?(p) && !@follow_symlinks
                Find.prune
                next
              end
              next unless File.file?(p)
              next unless @exts.include?(File.extname(p).downcase)
              out << read_file(p)
            end
          elsif File.file?(path)
            out << read_file(path)
          end
        end
        out
      end

      private

      def read_file(path)
        content = File.read(path)
        { content: Utils.normalize_text(content), metadata: { path: path } }
      rescue => e
        Vision.logger.warn("Loader skipped #{path}: #{e.class}: #{e.message}")
        { content: "", metadata: { path: path, error: e.message } }
      end
    end
  end
end
