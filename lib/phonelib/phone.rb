# frozen_string_literal: true

module Phonelib
  # class for parsed phone number, includes validation and formatting methods
  class Phone
    # @!attribute [r] original
    # @return [String] original phone number passed for parsing
    attr_reader :original
    # @!attribute [r] extension
    # @return [String] phone extension passed for parsing after a number
    attr_reader :extension
    # @!attribute [r] national_number
    # @return [String] phone national number
    attr_reader :national_number

    # including module that has all phone analyzing methods
    include Phonelib::PhoneAnalyzer
    include Phonelib::PhoneExtendedData
    include Phonelib::PhoneFormatter
    include Phonelib::PhoneValidation

    # class initialization method
    # @param phone [String] Phone number for parsing
    # @param country [String|Symbol] Country specification for parsing.
    #   Must be ISO code of country (2 letters) like 'US', 'us' or :us
    #   for United States
    # @return [Phonelib::Phone] parsed phone instance
    def initialize(phone, country = nil)
      @original, @extension = separate_extension(phone.to_s)
      @extension = @extension.delete('^0-9') if @extension

      if sanitized.empty?
        @data = {}
        @diagnostic_possibility = :impossible
      else
        @passed_country = passed_country(country)
        @data = analyze(sanitized, @passed_country)
        # must run before anything memoizes validity or country
        if Phonelib.double_zero_preference == :national || !any_valid?(@data)
          national_double_zero_fallback(country)
        end
        # the national number must come from the country #country reports:
        # another entry can be a possible-only match, and mixing entries makes
        # e164 splice one country's code onto another's number (issue #355)
        @national_number = country_data ? country_data[:national] : sanitized
        @diagnostic_possibility = diagnostic_possibility
      end
    end

    # method returns string representation of parsed phone
    def to_s
      valid? ? e164 : original
    end

    # Compare a phone number against a string or other parsed number
    # @param other [String|Phonelib::Phone] Phone number to compare against
    # @return [Boolean] result of equality comparison
    def ==(other)
      other = Phonelib.parse(other) unless other.is_a?(Phonelib::Phone)
      return (e164 == other.e164) if valid? && other.valid?
      original == other.original
    end

    # method to get sanitized phone number (only numbers)
    # @return [String] Sanitized phone number
    def sanitized
      @sanitized ||=
          vanity_converted(@original).gsub(
              Phonelib.strict_check ? cr('^\+') : cr(Phonelib.sanitize_regex),
              '')
    end

    # Returns whether the original input begins with an explicit + or 00
    # international prefix after parser-recognized leading formatting.
    # @return [Boolean] original input has an explicit international prefix
    def explicit_international_prefix?
      !!original_starts_with_plus_or_double_zero?
    end

    # Returns all phone types that matched valid patterns
    # @return [Array] all valid phone types
    def types
      @types ||= @data.flat_map { |_iso2, data| data[:valid] }.uniq
    end

    # Returns all possible types that matched possible patterns
    # @return [Array] all possible phone types
    def possible_types
      @possible_types ||= @data.flat_map { |_iso2, data| data[:possible] }.uniq
    end

    # Returns first phone type that matched
    # @return [Symbol] valid phone type
    def type
      types.first
    end

    # Returns human representation of all matched phone types
    # @return [Array] Array of human readable valid phone types
    def human_types
      types.map { |type| Core::TYPES_DESC[type] }
    end

    # Return human representation of phone type
    # @return [String] Human readable valid phone type
    def human_type
      Core::TYPES_DESC[type]
    end

    # Returns all countries that matched valid patterns
    # @return [Array] Possible ISO2 country codes array
    def countries
      @countries ||= @data.keys
    end

    # Return countries with valid patterns
    # @return [Array] Valid ISO2 country codes array
    def valid_countries
      @valid_countries ||= countries.select do |iso2|
        @data[iso2][:valid].any?
      end
    end

    # Return valid country
    # @return [String] valid ISO2 country code
    def valid_country
      return @valid_country if defined?(@valid_country)

      @valid_country = main_country(valid_countries)
    end

    # Returns first country that matched valid patterns
    # @return [String] valid country ISO2 code or first matched country code
    def country
      return @country if defined?(@country)

      @country = valid_country || main_country(countries)
    end

    # Returns whether a current parsed phone number is valid
    # @return [Boolean] parsed phone is valid
    def valid?
      return @valid if defined?(@valid)

      @valid = @data.any? { |_iso2, data| data[:valid].any? }
    end

    # Returns whether a current parsed phone number is invalid
    # @return [Boolean] parsed phone is invalid
    def invalid?
      !valid?
    end

    # Returns whether a current parsed phone number is possible
    # @return [Boolean] parsed phone is possible
    def possible?
      return @possible if defined?(@possible)

      @possible = @data.any? { |_iso2, data| data[:possible].any? }
    end

    # Returns whether a current parsed phone number is impossible
    # @return [Boolean] parsed phone is impossible
    def impossible?
      !possible?
    end

    # returns local number
    # @return [String] local number
    def local_number
      return national unless possible?
      format_match, format_string = formatting_data

      if format_string =~ /^.*[0-9]+.*\$1/ && format_match
        format_string.gsub(/^.*\$2/, '$2')
          .gsub(/\$\d/) { |el| format_match[el[1].to_i] }
      else
        national
      end
    end

    # Returns whether a current parsed phone number is valid for specified
    # country
    # @param country [String|Symbol] ISO code of country (2 letters) like 'US',
    #   'us' or :us for United States
    # @return [Boolean] parsed phone number is valid
    def valid_for_country?(country)
      country = country.to_s.upcase
      tdata = analyze(sanitized, passed_country(country))
      tdata.find do |iso2, data|
        country == iso2 && data[:valid].any?
      end.is_a? Array
    end

    # Returns whether a current parsed phone number is invalid for specified
    # country
    # @param country [String|Symbol] ISO code of country (2 letters) like 'US',
    #   'us' or :us for United States
    # @return [Boolean] parsed phone number is invalid
    def invalid_for_country?(country)
      !valid_for_country?(country)
    end

    private

    # @private analyzing results of the country that #country resolved to.
    # Every value derived from a single country (national number, format,
    # national prefix) must be read through here so they cannot disagree.
    def country_data
      @data[country]
    end

    # @private checks whether analyze result has any valid country entry
    def any_valid?(data)
      data.values.any? { |d| d[:valid].any? }
    end

    # @private checks whether analyze result has any possible country entry
    def any_possible?(data)
      data.values.any? { |d| d[:possible].any? }
    end

    # @private a leading 00 is read as an international prefix first; when
    # that reading is not valid (or always, with double_zero_preference set to
    # :national), retry it as national digits of the passed or default country.
    # With :international_only, countries whose own international prefix
    # matches the 00 are skipped: no national number of theirs starts with 00
    def national_double_zero_fallback(country)
      return unless (country || Phonelib.default_country) &&
                    significant_original_s.start_with?('00') &&
                    original_starts_with_plus_or_double_zero?

      @original_starts_with_plus_or_double_zero = false
      national_country = passed_country(country)
      # only the passed or default country: parsing strips its IDD again and
      # would read the remaining digits as another country's national number
      national_countries = country_or_default_country(national_country)
      if Phonelib.double_zero_preference == :international_only
        national_countries = national_countries.reject { |c| country_international_prefix?(c) }
        if national_countries.empty?
          @original_starts_with_plus_or_double_zero = true
          return
        end
      end

      national_data = analyze(sanitized, national_countries).slice(*national_countries)
      if national_reading_better?(national_data)
        @passed_country = national_country
        @data = national_data
      else
        @original_starts_with_plus_or_double_zero = true
      end
    end

    # @private a valid national reading wins; a possible one only when the
    # international reading is not even possible
    def national_reading_better?(national_data)
      return true if any_valid?(national_data)

      !any_possible?(@data) && any_possible?(national_data)
    end

    # @private extracts extension from passed phone number if provided
    def separate_extension(original)
      return [original, ''] unless Phonelib.extension_separate_symbols

      regex = if Phonelib.extension_separate_symbols.is_a?(Array)
                cr("#{Phonelib.extension_separate_symbols.join('|')}")
              else
                cr("[#{Phonelib.extension_separate_symbols}]")
              end
      if original.instance_of?(String) && !original.match?(regex)
        # what split gives without a separator: a copy of the number and an
        # empty extension (US-ASCII, as from [].join)
        return original.empty? ? ['', ''] : [String.new(original), NO_EXTENSION]
      end

      split = (original || '').split regex
      [split.first || '', split[1..-1] && split[1..-1].join || '']
    end

    # @private empty extension as split returns it; initialize replaces it
    NO_EXTENSION = String.new(encoding: Encoding::US_ASCII).freeze
    private_constant :NO_EXTENSION

    # @private get main country for code among provided countries
    def main_country(countries_array)
      countries_array.find do |iso2|
        @data[iso2][Core::MAIN_COUNTRY_FOR_CODE] == 'true'
      end || countries_array.first
    end
  end
end
