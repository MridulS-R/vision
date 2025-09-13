# frozen_string_literal: true

require "digest"

module Vision
  module Utils
    module_function

    def normalize_text(str)
      return "" if str.nil?
      str = str.encode("UTF-8", invalid: :replace, undef: :replace, replace: "?")
      str.gsub("\r\n", "\n").gsub("\r", "\n").strip
    end

    def with_retries(max_retries: 3, backoff: 0.5, on: [StandardError])
      tries = 0
      begin
        return yield
      rescue *on => e
        tries += 1
        if tries <= max_retries
          sleep(backoff * (2**(tries - 1)))
          retry
        else
          raise e
        end
      end
    end

    def sha256(str)
      Digest::SHA256.hexdigest(str.to_s)
    end

    def cosine_similarity(a, b)
      dot = 0.0
      na = 0.0
      nb = 0.0
      a.each_with_index do |ai, i|
        bi = b[i]
        dot += ai * bi
        na += ai * ai
        nb += bi * bi
      end
      denom = Math.sqrt(na) * Math.sqrt(nb)
      return 0.0 if denom.zero?
      dot / denom
    end

    def l2_distance(a, b)
      sum = 0.0
      a.each_with_index { |ai, i| sum += (ai - b[i])**2 }
      Math.sqrt(sum)
    end

    def dot_product(a, b)
      a.each_with_index.reduce(0.0) { |acc, (ai, i)| acc + ai * b[i] }
    end
  end
end
