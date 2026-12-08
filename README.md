## Phonelib

[![Built in integration with JetBrains RubyMine](https://github.com/daddyz/phonelib/blob/master/icon_RubyMine.png?raw=true)](https://www.jetbrains.com/ruby/)
[![Gem Version](https://badge.fury.io/rb/phonelib.svg)](http://badge.fury.io/rb/phonelib)
[![CI](https://github.com/daddyz/phonelib/actions/workflows/ci.yml/badge.svg?branch=master)](https://github.com/daddyz/phonelib/actions/workflows/ci.yml)
[![Code Coverage](https://qlty.sh/gh/daddyz/projects/phonelib/coverage.svg)](https://qlty.sh/gh/daddyz/projects/phonelib)
[![Maintainability](https://qlty.sh/gh/daddyz/projects/phonelib/maintainability.svg)](https://qlty.sh/gh/daddyz/projects/phonelib)
[![Inline docs](http://inch-ci.org/github/daddyz/phonelib.svg?branch=master)](http://inch-ci.org/github/daddyz/phonelib)

Phonelib is a gem allowing you to validate phone number. All validations are based on [Google libphonenumber](https://github.com/googlei18n/libphonenumber).
Currently it can make basic validations and formatting to e164 international number format and national number format with prefix.
But it still doesn't include all Google's library functionality.

## Incorrect parsing or validation

In case your phone number is incorrectly parsed, you can check original libphonenumber for result [here](https://htmlpreview.github.io/?https://github.com/google/libphonenumber/blob/master/javascript/i18n/phonenumbers/demo-compiled.html) and in case of same parse result [open an issue for them](http://issuetracker.google.com/issues/new?component=192347). This gem's data is based on it.
If you can't wait for libphonenumber to resolve the issue, try to use ```Phonelib.add_additional_regex``` and ```Phonelib.additional_regexes``` methods.

## Information

### Change Log

Change log can be found in repo's releases page
https://github.com/daddyz/phonelib/releases

### Bug reports

If you discover a problem with Phonelib gem, let us know about it.
https://github.com/daddyz/phonelib/issues

### Example application

You can see an example of ActiveRecord validation by phonelib working in spec/dummy application of this gem

## Getting started

Phonelib was written and tested on Rails >= 3.1. You can install it by adding in to your Gemfile with:

``` ruby
gem 'phonelib'
```

Run the bundle command to install it.

To set the default country or several default countries for parsing (country names are [ISO 3166-1 Alpha-2](http://en.wikipedia.org/wiki/ISO_3166-1_alpha-2) codes), create a initializer in <tt>config/initializers/phonelib.rb</tt>:

``` ruby
Phonelib.default_country = "CN"
Phonelib.default_country = ['CN', 'FR']
```

To use the ability to parse special numbers (Short Codes, Emergency etc.) you can set ```Phonelib.parse_special```. This is disabled by default

``` ruby
Phonelib.parse_special = true
```

To allow vanity phone numbers conversion you can set ```Phonelib.vanity_conversion``` to ```true```. This will convert characters in passed phone number to their numeric representation (800-CALL-NOW will be 800-225-5669).

``` ruby
Phonelib.vanity_conversion = true
```

To disable sanitizing of passed phone number (keeping digits only)

``` ruby
Phonelib.strict_check = true
```

To disable country reset during parsing in case phone starts with + sign and country specified but country phone prefix doesn't match phone's prefix

``` ruby
Phonelib.ignore_plus = true
```

To change sanitized symbols on parsed number, so non-specified symbols won't be wiped and will fail the parsing

``` ruby
Phonelib.sanitize_regex = '[\.\-\(\) \;\+]'
```

To disable sanitizing of double prefix on passed phone number

```ruby
Phonelib.strict_double_prefix_check = true
```

A number starting with ```00``` is read as an international number first (default). When that number is not valid and a country is passed or set as default, it is read as a national number of that country instead, so ```0061 2345 678``` with FR becomes ```+33612345678```. If you validate national numbers with extra zero (double), you can make the national reading win whenever it is valid.`

``` ruby
Phonelib.default_country = 'FR'
Phonelib.parse('00687751234').e164 # => "+687751234" (New Caledonia)
Phonelib.double_zero_preference = :national
Phonelib.parse('00687751234').e164 # => "+33687751234" (France)
```

To never read a number starting with ```00``` as a national number when ```00``` is the international prefix of the passed or default country, set ```:international_only```. A truncated or mistyped international number then stays invalid instead of becoming a valid number of that country. Countries whose international prefix is not ```00``` (for example JP, where national numbers like ```0066 812 345``` exist) still get the national reading.

``` ruby
Phonelib.default_country = 'FR'
Phonelib.parse('00612345678').valid? # => true ("+33612345678")
Phonelib.double_zero_preference = :international_only
Phonelib.parse('00612345678').valid? # => false
Phonelib.parse('0066812345', 'JP').valid? # => true
```

To set different extension separator on formatting, this setting doesn't affect parsing. Default setting is ';'

``` ruby
Phonelib.extension_separator = ';'
```

To set symbols that are used for separating extension from phone number for parsing use ```Phonelib.extension_separate_symbols``` method. Default value is '#;'. In case string is passed each one of the symbols in the string will be treated as possible separator, in case array was passed each string in array will be treated as possible separator.

``` ruby
Phonelib.extension_separate_symbols = '#;'           # for single symbol separator
Phonelib.extension_separate_symbols = %w(ext # ; extension) # each string will be treated as separator
```

In case you need to overwrite some Google's libphonenumber library data, you need to assign file path to this setter. File should be Marshal.dump'ed with existing structure like in ```Phonelib.phone_data```. Gem is simply doing ```merge``` between hashes.

``` ruby
Phonelib.override_phone_data = '/path/to/override_phone_data.dat'
```

In case you want to add some custom or still not updated regex patterns for certain type you can use additional regexes feature in a following way:

``` ruby
Phonelib.add_additional_regex :us, Phonelib::Core::MOBILE, '[5]{10}' # this will add number 1-555-555-5555 to be valid
Phonelib.add_additional_regex :gb, Phonelib::Core::MOBILE, '[1]{5}' # this will add number 44-11-111 to be valid
# you can also specify all regexes using this method
Phonelib.additional_regexes = [[:us, :mobile, "[5]{10}"], [:gb, :mobile, "[1]{5}"]]
# or just use dump method to keep them altogether
Phonelib.dump_additional_regexes # => [["US", :mobile, "[5]{10}"], ["GB", :mobile, "[1]{5}"]
```

(!) For a list of available types refer to this readme.

(!) Please note that regex should be added as string

In case phone number that was passed for parsing has "+" sign in the beginning, library will try to detect a country regarding the provided one.

### ActiveRecord Integration

This gem adds validator for active record.
Basic usage:

``` ruby
validates :attribute, phone: true
```

This will enable Phonelib validator for field "attribute". This validator checks that passed value is valid phone number.
Please note that passing blank value also fails.

Additional options:

``` ruby
validates :attribute, phone: { possible: true, allow_blank: true, types: [:voip, :mobile], country_specifier: -> phone { phone.country.try(:upcase) } }
```

<tt>possible: true</tt> - enables validation to check whether the passed number is a possible phone number (not strict check).
Refer to [Google libphonenumber](http://code.google.com/p/libphonenumber/) for more information on it.

<tt>allow_blank: true</tt> - when no value passed then validation passes

<tt>types: :mobile</tt> or <tt>types: [:voip, :mobile]</tt> - allows to validate against specific phone types patterns,
if mixed with <tt>possible</tt> will check if number is possible for specified type

<tt>countries: :us</tt> or <tt>countries: [:us, :ca]</tt> - allows to validate against specific countries, 
if mixed with <tt>possible</tt> will check if number is possible for specified countries

<tt>country_specifier: :method_name</tt> or <tt>country_specifier: -> instance { instance.country.try(:upcase) }</tt> - allows to specify country for validation dynamically for each validation. Usefull when phone is stored as national number without country prefix.

<tt>extensions: false</tt> - set to perform check for phone extension to be blank

<tt>require_international_prefix: true</tt> - requires the original value to use <tt>+</tt> or <tt>00</tt> as its explicit international marker. The marker may follow leading formatting characters recognized by the parser. This option does not change the parser or the formatted output.

<tt>format: :e164</tt> - requires the original value to match Phonelib's canonical <tt>+</tt>-prefixed E.164 representation: 2 to 15 total ASCII digits, beginning with 1-9, with no spaces, punctuation, or extension. Unsupported formats raise an <tt>ArgumentError</tt> when the validator is configured.

<tt>detailed_errors: true</tt> - adds a specific, namespaced ActiveModel error
for each failed phone rule. It is opt-in; without it the validator keeps adding
the single <tt>:invalid</tt> error used by previous Phonelib versions. Enabling
it changes error reporting only, not which values the existing validator
accepts.

``` ruby
validates :phone, phone: {
  types: :mobile,
  countries: :us,
  extensions: false,
  detailed_errors: true
}

record.errors.details[:phone] # ActiveModel 5+
# [{ error: :phone_type_not_allowed, allowed_types: [:mobile], ... }]

record.errors.messages[:phone]
# ["has a phone type that is not allowed"]

record.errors.full_messages
# ["Phone has a phone type that is not allowed"]
```

On older ActiveModel versions, the detailed types still drive translated
<tt>errors.messages</tt>, but <tt>Errors#details</tt> is not provided by the
framework.

Detailed ActiveModel error types are prefixed with <tt>phone_</tt> so they do
not collide with generic Rails errors such as <tt>:too_short</tt>. Phonelib
ships English defaults for every detailed error. Applications can override
them through the normal I18n hierarchy, for example:

``` yaml
es:
  errors:
    messages:
      phone_too_short: "es demasiado corto"
      phone_invalid: "no es un número telefónico válido"
```

### Basic usage

To check if phone number is valid simply run:

``` ruby
Phonelib.valid?('123456789') # returns true or false
```

Additional methods:

``` ruby
Phonelib.valid? '123456789'      # checks if passed value is valid number
Phonelib.invalid? '123456789'    # checks if passed value is invalid number
Phonelib.possible? '123456789'   # checks if passed value is possible number
Phonelib.impossible? '123456789' # checks if passed value is impossible number
```

There is also option to check if provided phone is valid for specified country.
Country should be specified as two letters country code (like "US" for United States).
Country can be specified as String <tt>'US'</tt> or <tt>'us'</tt> as well as symbol <tt>:us</tt>.

``` ruby
Phonelib.valid_for_country? '123456789', 'XX'   # checks if passed value is valid number for specified country
Phonelib.invalid_for_country? '123456789', 'XX' # checks if passed value is invalid number for specified country
```

Additionally you can run:

``` ruby
phone = Phonelib.parse('123456789')
phone = Phonelib.parse('+1 (972) 123-4567', 'US')
```

Parsed phones expose immutable validation diagnostics without requiring Rails:

``` ruby
phone = Phonelib.parse('+1 253000')

phone.errors.details
# [{ error: :too_short, actual_length: 6, expected_lengths: [10] }]

phone.errors.messages
# ["is too short"]

phone.errors.full_messages
# ["is too short"] # no model attribute exists in the core API
```

Use <tt>validation</tt> when the result or a validation policy is also needed:

``` ruby
result = phone.validation(
  possible: true,
  types: :mobile,
  countries: [:us, :ca],
  extensions: false
)

result.valid?       # whether all requested rules passed
result.invalid?
result.phone        # the same parsed Phone instance
result.errors       # Phonelib::Errors
result.error        # first ValidationError, or nil
result.possibility  # :possible, :possible_local_only, or :impossible
```

<tt>possible_local_only</tt> means the number has a length that can be dialed
within its local area but lacks the information required for general dialing.
It is exposed as diagnostic context; <tt>validation(possible: true)</tt> still
follows the existing <tt>Phone#possible?</tt> result and therefore reports
<tt>:not_possible</tt> for a local-only number.

Core diagnostic codes are deliberately short because they already live in
<tt>Phonelib::ValidationError</tt>:

* <tt>:not_a_number</tt>
* <tt>:invalid_country_code</tt>
* <tt>:too_short</tt>
* <tt>:too_long</tt>
* <tt>:invalid_length</tt>
* <tt>:not_possible</tt>
* <tt>:invalid</tt>
* <tt>:type_not_allowed</tt>
* <tt>:country_not_allowed</tt>
* <tt>:extension_not_allowed</tt>

Successful validity and possibility are represented by the result, not by
error codes.

Messages can be translated in plain Ruby without adding an I18n dependency to
Phonelib. Pass any callable that accepts an I18n-style key and keyword values:

``` ruby
translator = -> key, default:, **values do
  I18n.t(key, default: default, **values)
end

phone.errors.messages(translator: translator)
```

You can pass phone number with extension, it should be separated with <tt>;</tt> or <tt>#</tt> signs from the phone number.

Returned value is object of <tt>Phonelib::Phone</tt> class which have following methods:

``` ruby
# basic validation methods
phone.valid?
phone.invalid?
phone.possible?
phone.impossible?

# validations for countries
phone.valid_for_country? 'XX'
phone.invalid_for_country? 'XX'
```

You can also fetch matched valid phone types

``` ruby
phone.types          # returns array of all valid types
phone.type           # returns first element from array of all valid types
phone.possible_types # returns array of all possible types
```

Possible types:
* <tt>:premium_rate</tt> - Premium Rate
* <tt>:toll_free</tt> - Toll Free
* <tt>:shared_cost</tt> - Shared Cost
* <tt>:voip</tt> - VoIP
* <tt>:personal_number</tt> - Personal Number
* <tt>:pager</tt> - Pager
* <tt>:uan</tt> - UAN
* <tt>:voicemail</tt> - VoiceMail
* <tt>:fixed_line</tt> - Fixed Line
* <tt>:mobile</tt> - Mobile
* <tt>:fixed_or_mobile</tt> - Fixed Line or Mobile (if both mobile and fixed pattern matches)
* <tt>:short_code</tt>
* <tt>:emergency</tt>
* <tt>:carrier_specific</tt>
* <tt>:sms_services</tt>
* <tt>:expanded_emergency</tt>
* <tt>:no_international_dialling</tt>
* <tt>:carrier_services</tt>
* <tt>:directory_services</tt>
* <tt>:standard_rate</tt>
* <tt>:carrier_selection_codes</tt>
* <tt>:area_code_optional</tt>

Or you can get human representation of matched types

``` ruby
phone.human_types # return array of human representations of valid types
phone.human_type  # return human representation of first valid type
```

Also you can fetch all matched countries

``` ruby
phone.countries       # returns array of all matched countries
phone.country         # returns valid_country when there is one, otherwise the main country for the code among all matched countries
phone.valid_countries # returns array of countries where phone was matched against valid pattern
phone.valid_country   # returns the main country for the code among valid countries, or the first of them
phone.country_code    # returns country phone prefix
phone.national_number # returns national number of the country returned by phone.country
```

Also it is possible to get formatted phone number

``` ruby
phone.international      # returns formatted e164 international phone number
phone.national           # returns formatted national number with national prefix
phone.area_code          # returns area code of parsed number or nil
phone.local_number       # returns local number
phone.extension          # returns extension provided with phone
phone.full_e164          # returns e164 phone representation with extension
phone.full_international # returns formatted international number with extension
```

You can pass <tt>false</tt> to <tt>national</tt> and <tt>international</tt> methods in order to get unformatted representations

``` ruby
phone.international(false) # returns unformatted international phone
phone.national(false)      # returns unformatted national phone
```

You can get E164 formatted number

``` ruby
phone.e164 # returns number in E164 format
```

You can get a ```tel:``` (RFC 3966) or ```fax:``` URI to use as a link href. The extension, if any, becomes the ```ext``` parameter

``` ruby
phone.tel_uri # returns "tel:+12125551234;ext=99" for "+1 212-555-1234;99"
phone.fax_uri # returns "fax:+12125551234;ext=99" for "+1 212-555-1234;99"
```

You can define prefix for ```international``` and ```e164``` related methods to get formatted number prefixed with anything you need.

``` ruby
phone.international('00')      # returns formatted international number prefixed by 00 instead of +
phone.e164('00')               # returns e164 represantation of a number prefixed by 00 instead of +
phone.full_international('00') # returns formatted international number with extension prefixed by 00 instead of +
phone.full_e164('00')          # returns e164 represantation of a number with extension prefixed by 00 instead of +
phone.international_00         # same as phone.international('00'). 00 can be replaced with whatever you need
phone.e164_00                  # same as phone.international('00') 
```

There is a ```to_s``` method, it will return ```e164``` in case number is valid and ```original``` otherwise

``` ruby
phone.to_s # returns number in E164 format if number is valid or original otherwise
```

You can compare 2 instances of ```Phonelib::Phone``` with ```==``` method or just use it with string

```ruby 
phone1 = Phonelib.parse('+12125551234') # Phonelib::Phone instance
phone2 = Phonelib.parse('+12125551234') # Phonelib::Phone instance
phone1 == phone2                        # returns true
phone1 == '+12125551234'                # returns true
phone1 == '12125551234;123'             # returns true
```

There is extended data available for numbers. It will return <tt>nil</tt> in case there is no data or phone is impossible.
Can return array of values in case there are some results for specified number

``` ruby
phone.geo_name # returns geo name of parsed phone
phone.timezone # returns timezone name of parsed phone
phone.carrier  # returns carrier name of parsed phone
```

Phone class has following attributes

``` ruby
phone.original        # string that was passed as phone number
phone.sanitized       # sanitized phone number (only digits left)
```

### How it works

Gem includes data from Google libphonenumber which has regex patterns for validations.
Valid patterns are more specific to phone type and country.
Possible patterns as usual are patterns with number of digits in number.

### Development and tests

Everyone can do whatever he wants, the only limit is your imagination.
Just don't forget to write test before the pull request.
In order to run test without Rails functionality simply use

```
bundle exec rake spec
```

If you want to run including Rails environment, you need to set <tt>BUNDLE_GEMFILE</tt> while running the spec task, for example:

```
BUNDLE_GEMFILE=gemfiles/Gemfile.rails-3.2.x bundle exec rake spec
```

Gemfiles can be found in <tt>gemfiles</tt> folder, there are gemfiles for Rails 3.1, 3.2, 4, 5 and 5.1.
