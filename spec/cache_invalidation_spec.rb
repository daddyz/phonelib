require 'phonelib'
require 'tempfile'

describe 'phone data overrides' do
  it 'rebuilds cached international-prefix patterns after an override' do
    original_override = Phonelib.override_phone_data
    original_data = Marshal.load(File.binread('data/phone_data.dat'))
    override_data = {
      'US' => original_data['US'].merge(international_prefix: '7654321')
    }
    override_file = Tempfile.new('phonelib-override')
    override_file.binmode
    Marshal.dump(override_data, override_file)
    override_file.close

    begin
      Phonelib.override_phone_data = nil
      Phonelib.phone_regexp_cache.clear
      Phonelib.parse('01116502530000')

      Phonelib.override_phone_data = override_file.path

      expect(Phonelib.parse('765432116502530000')).to be_valid
    ensure
      Phonelib.override_phone_data = original_override
      Phonelib.phone_regexp_cache.clear
      override_file.unlink
    end
  end

  it 'formats each phone with the national prefix of the data it was parsed with' do
    original_override = Phonelib.override_phone_data
    original_data = Marshal.load(File.binread('data/phone_data.dat'))
    override_files = %w(0 9).map do |national_prefix|
      override_data = {
        'FR' => original_data['FR'].merge(formats: [], national_prefix: national_prefix,
                                          national_prefix_formatting_rule: '$NP$FG')
      }
      override_file = Tempfile.new('phonelib-override')
      override_file.binmode
      Marshal.dump(override_data, override_file)
      override_file.close
      override_file
    end

    begin
      Phonelib.override_phone_data = override_files[0].path
      phone_parsed_before = Phonelib.parse('+33123456789')

      # formatted for the first time with the data it was parsed with
      Phonelib.override_phone_data = override_files[1].path
      expect(phone_parsed_before.national).to eq('012 345 6789')

      expect(Phonelib.parse('+33123456789').national).to eq('912 345 6789')
    ensure
      Phonelib.override_phone_data = original_override
      override_files.each(&:unlink)
    end
  end
end
