# frozen_string_literal: true

require "rails/generators"

module Vision
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def copy_initializer
        template "initializer.rb", "config/initializers/vision.rb"
      end

      def create_migration
        timestamp = Time.now.utc.strftime("%Y%m%d%H%M%S")
        migration_file = "db/migrate/#{timestamp}_create_vision_vectors.rb"
        template "migration.rb", migration_file
      end

      def create_model
        template "vector_record.rb", "app/models/vision/vector_record.rb"
      end
    end
  end
end
