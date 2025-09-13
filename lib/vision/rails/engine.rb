# frozen_string_literal: true

require "rails/engine"

module Vision
  module Rails
    class Engine < ::Rails::Engine
      isolate_namespace Vision
      config.generators.api_only = true
    end
  end
end
