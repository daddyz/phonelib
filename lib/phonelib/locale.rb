# frozen_string_literal: true

module Phonelib
  module Locale
    FILES = Dir[File.expand_path('locale/*.yml', __dir__)].freeze

    def self.register
      require 'yaml'

      # Look up application translations before registering the default files:
      # the lookup initializes a lazy backend using its existing load path.
      FILES.each do |file|
        YAML.load_file(file).each do |locale, data|
          data['errors']['messages'].each do |key, message|
            # Pass the full key instead of a scope: i18n < 1.8.3 doesn't accept options
            # here, and some later versions accept the scope but ignore it.
            full_key = ['errors', 'messages', key].join(I18n.default_separator)
            unless I18n.backend.exists?(locale, full_key)
              I18n.backend.store_translations(locale, errors: { messages: { key => message } })
            end
          end
        end
      end

      # Future reloads load gem defaults before application overrides, without
      # reloading the current backend or discarding its stored translations.
      I18n.load_path.replace(FILES | I18n.load_path)
    end
  end
end
