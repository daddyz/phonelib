# frozen_string_literal: true

module Phonelib
  # @private helper methods for analyser
  module PhoneAnalyzerHelper
    # @private cache kinds of full_regex_for_data, by parse_special, pattern
    # type and country_optional
    FULL_REGEX_KINDS = Hash[[true, false].map do |parse_special|
      kinds_by_type = [Core::VALID_PATTERN, Core::POSSIBLE_PATTERN].map do |type|
        kinds_by_optional = [true, false].map do |country_optional|
          [country_optional, [:full_regex, parse_special, type, country_optional].freeze]
        end
        [type, Hash[kinds_by_optional].freeze]
      end
      [parse_special, Hash[kinds_by_type].freeze]
    end].freeze

    # @private cache kinds of the general possible pattern, by parse_special
    GENERAL_POSSIBLE_KINDS = { true => :general_possible_with_special, false => :general_possible }.freeze

    private

    def decorate_analyze_result(result)
      if result.size == 1
        result
      else
        matched_countries = country_or_default_country(nil) & result.keys
        matched_countries = result.keys.take(1) if matched_countries.size == 0
        result = result.keep_if {|k, _v| matched_countries.include?(k) } if matched_countries
        Hash[result.take(1)]
      end
    end

    def original_starts_with_plus_or_double_zero?
      return @original_starts_with_plus_or_double_zero if defined?(@original_starts_with_plus_or_double_zero)

      @original_starts_with_plus_or_double_zero = significant_original_s[0] == Core::PLUS_SIGN || significant_original_s[0..1] == '00' && significant_original_s[2..-1] =~ cr('[1-9]+')
    end

    # converts symbols in phone to numbers
    def vanity_converted(phone)
      return phone unless Phonelib.vanity_conversion

      (phone || '').gsub(cr('[a-zA-Z]')) do |c|
        c.upcase!
        # subtract "A"
        n = (c.ord - 65) / 3
        # account for #7 & #9 which have 4 chars
        n -= 1 if c.match(Core::VANITY_4_LETTERS_KEYS_REGEX)
        (n + 2).to_s
      end
    end

    # defines if to validate against single country or not
    def passed_country(country)
      code = country_prefix(country)
      if !Phonelib.ignore_plus && original_starts_with_plus_or_double_zero? && code &&
         !country_international_prefix?(country) && !sanitized.delete_prefix('00').start_with?(code)
        # in case number passed with + or 00 but it doesn't start with passed
        # country prefix
        country = nil
      end
      country
    end

    # returns country prefix for provided country or nil
    def country_prefix(country)
      country = normalize_passed_country(country)
      Phonelib.phone_data[country] && \
        Phonelib.phone_data[country][Core::COUNTRY_CODE]
    end

    # caches regular expression, reusing it for later lookups
    def cr(regexp)
      Phonelib.phone_regexp_cache[regexp] ||= Regexp.new(block_given? ? yield(regexp) : regexp).freeze
    end

    # caches regular expression built from a country data or format hash,
    # keyed by the hash itself so the source string is only built on a miss,
    # sharing the regexp of cr for an equal source
    def cr_for(kind, data)
      cache = Phonelib.phone_data_regexp_cache[kind] ||= {}.compare_by_identity
      cache[data] ||= cr(yield)
    end

    # regex matching the country code at the start of the number
    def country_code_regex(data)
      cr_for(:country_code, data) { "^#{data[Core::COUNTRY_CODE]}" }
    end

    # caches regular expression matching the whole string against the pattern
    def cr_anchored(regexp)
      Phonelib.phone_anchored_regexp_cache[regexp] ||= Regexp.new("\\A(?:#{regexp})\\z").freeze
    end

    # defines whether country can have double country prefix in number
    def country_can_dp?(country)
      Phonelib.phone_data[country] &&
        Phonelib.phone_data[country][Core::DOUBLE_COUNTRY_PREFIX_FLAG] &&
        !original_starts_with_plus_or_double_zero? &&
        original_s.start_with?(Phonelib.phone_data[country][Core::COUNTRY_CODE])
    end

    # changes phone to with/without double country prefix
    def changed_dp_phone(country, phone)
      data = Phonelib.phone_data[country]
      return if data.nil? || data[Core::DOUBLE_COUNTRY_PREFIX_FLAG].nil?

      country_code = Phonelib.phone_data[country][Core::COUNTRY_CODE]
      if phone.start_with? country_code * 2
        # remove double prefix in case it is there
        phone.gsub(country_code_regex(data), '')
      else
        "#{country_code}#{phone}"
      end
    end

    # checks if country can have numbers with double country prefixes
    #
    # ==== Attributes
    #
    # * +data+ - country data used for parsing
    # * +phone+ - phone number being parsed
    # * +parsed+ - parsed regex match for phone
    def double_prefix_allowed?(data, phone, parsed = {})
      data[Core::DOUBLE_COUNTRY_PREFIX_FLAG] &&
        phone =~ country_code_regex(data) &&
        parsed && (parsed[:valid].nil? || parsed[:valid].empty?) &&
        !original_starts_with_plus_or_double_zero?
    end

    # Returns original number passed if it's a string or empty string otherwise
    def original_s
      @original_s ||= @original.is_a?(String) ? @original : ''
    end

    # Returns original number without the leading characters that libphonenumber
    # drops in extractPossibleNumber, so a plus or 00 written behind punctuation
    # like "(+501) 623-6848" is still recognized as leading. Vanity conversion
    # runs first, the same way +sanitized+ applies it, so leading letters that
    # convert to significant digits are not stripped as junk.
    def significant_original_s
      @significant_original_s ||= vanity_converted(original_s).sub(cr('\A[^0-9+]+'), '')
    end

    # Get country that was provided or default country in needable format
    #
    # ==== Attributes
    #
    # * +country+ - country passed for parsing
    # * +phone+ - phone being analyzed: only the original number keeps the
    #   default country for its IDD prefix, never the digits left once an IDD
    #   is stripped, even when they start with another IDD alternative
    def country_or_default_country(country, phone = sanitized)
      country ||= if !original_starts_with_plus_or_double_zero? ||
                     phone == sanitized && country_international_prefix?(Phonelib.default_country)
                    Phonelib.default_country
                  end

      if country.is_a?(Array)
        country.compact.map { |e| normalize_passed_country(e) }
      else
        [country && normalize_passed_country(country)]
      end
    end

    # Keep the origin country long enough to strip its own IDD prefix.
    # A leading plus is already international, not an origin-country IDD.
    def country_international_prefix?(country)
      return false if significant_original_s[0] == Core::PLUS_SIGN

      Array(country).any? do |iso2|
        data = Phonelib.phone_data[normalize_passed_country(iso2)]
        prefix = data && data[Core::INTERNATIONAL_PREFIX]
        prefix && !prefix.empty? && sanitized.match?(cr("^(?:#{prefix})"))
      end
    end

    # constructs full regex for phone validation for provided phone data
    # (international prefix, country code, national prefix, valid number)
    #
    # ==== Attributes
    #
    # * +data+ - country data hash
    # * +country_optional+ - whether to put country code as optional group
    def full_regex_for_data(data, type, country_optional = true)
      special = Phonelib.parse_special ? true : false
      kind = FULL_REGEX_KINDS[special][type][country_optional ? true : false]
      cr_for(kind, data) do
        regex = +"^0{2}?(#{data[Core::INTERNATIONAL_PREFIX]})?(#{data[Core::COUNTRY_CODE]})#{country_optional ? '?' : ''}(#{data[Core::NATIONAL_PREFIX_FOR_PARSING] || data[Core::NATIONAL_PREFIX]})?"
        if data[Core::TYPES]
          regex << "("
          regex << type_regex(data[Core::TYPES][Core::GENERAL], type, special)
          regex << ")"
        end
        regex << "$"
      end
    end

    # Returns regex for type with special types if needed
    #
    # ==== Attributes
    #
    # * +data+ - country types data for single type
    # * +type+ - possible or valid regex type needed
    # * +special+ - whether to add special (short) numbers
    def type_regex(data, type, special = Phonelib.parse_special)
      if special && data[Core::SHORT] && data[Core::SHORT][type]
        "#{data[type]}|#{data[Core::SHORT][type]}"
      else
        data[type]
      end
    end

    # Check if phone match country data
    #
    # ==== Attributes
    #
    # * +phone+ - phone number for parsing
    # * +data+  - country data
    def phone_match_data?(phone, data, possible = false)
      return unless phone.match?(cr_for(:international_prefix_and_country_code, data) { "^0{2}?(#{data[Core::INTERNATIONAL_PREFIX]})?#{data[Core::COUNTRY_CODE]}" })

      type = possible ? Core::POSSIBLE_PATTERN : Core::VALID_PATTERN
      phone.match full_regex_for_data(data, type, false)
    end

    # checks if types has both :mobile and :fixed_line and replaces it with
    # :fixed_or_mobile in case both present
    def sanitize_fixed_mobile(types)
      Core::POSSIBLE_VALID_ARRAY.each do |key|
        if (Core::FIXED_LINE_OR_MOBILE_ARRAY - types[key]).empty?
          types[key] = types[key] - Core::FIXED_LINE_OR_MOBILE_ARRAY + Core::FIXED_OR_MOBILE_ARRAY
        end
      end
      types
    end

    # returns array of phone types for check for current country data
    #
    # ==== Attributes
    #
    # * +data+  - country data hash
    def types_for_check(data)
      fixed_or_mobile = data[Core::FIXED_LINE] == data[Core::MOBILE]
      types = Phonelib.parse_special ? PhoneAnalyzer::TYPES_FOR_CHECK_WITH_SPECIAL : PhoneAnalyzer::TYPES_FOR_CHECK
      types[fixed_or_mobile]
    end

    # Checks number against regex and compares match length
    #
    # ==== Attributes
    #
    # * +number+ - phone number for validation
    # * +regex+ - regex for perfoming a validation
    def number_match?(number, regex)
      number.match?(cr_anchored(regex))
    end

    # normalization for passed country unless we are not talking about International XXX
    def normalize_passed_country(country)
      return country if country.nil?
      country = country.to_s
      return country if country.start_with?('International')
      country.upcase
    end

  end
end
