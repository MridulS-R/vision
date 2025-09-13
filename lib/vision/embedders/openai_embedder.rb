# frozen_string_literal: true

begin
  require "openai"
rescue LoadError
end

require_relative "base"

module Vision
  module Embedders
    class OpenAIEmbedder < Base
      def initialize(dims: Vision.config.dims, model: "text-embedding-3-small", client: nil)
        super(dims: dims)
        @model = model
        @client = client || (defined?(::OpenAI) ? ::OpenAI::Client.new : nil)
        @batch_size = Vision.config.batch_size
        @max_retries = Vision.config.max_retries
        @retry_backoff = Vision.config.retry_backoff
      end

      def embed(texts)
        raise "openai gem not available" unless @client
        results = []
        texts.each_slice(@batch_size) do |batch|
          payload = { input: batch, model: @model }
          response = Vision::Utils.with_retries(max_retries: @max_retries, backoff: @retry_backoff) do
            @client.embeddings(parameters: payload)
          end
          vectors = (response["data"] || []).sort_by { |d| d["index"] || 0 }.map { |d| d["embedding"] }
          results.concat(vectors)
        end
        results
      end
    end
  end
end
