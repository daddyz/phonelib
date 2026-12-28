require 'phonelib'

describe 'International dialling prefixes' do
  before do
    @default_country = Phonelib.default_country
    Phonelib.default_country = nil
    data = Phonelib.phone_data.fetch('NL')
    @destination = data[:country_code] + data[:types][:mobile][:example_number]
  end

  after do
    Phonelib.default_country = @default_country
    Phonelib.double_zero_preference = :international
  end

  { 'AU' => '0011', 'KE' => '000', 'TZ' => '000', 'UG' => '000', 'NG' => '009' }.each do |country, prefix|
    it "parses #{country}'s international prefix with an explicit country" do
      phone = Phonelib.parse(prefix + @destination, country)
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('NL')
      expect(phone.e164).to eq('+' + @destination)
    end

    it "parses #{country}'s international prefix with a default country" do
      Phonelib.default_country = country
      phone = Phonelib.parse(prefix + @destination)
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('NL')
      expect(phone.e164).to eq('+' + @destination)
    end
  end

  it 'uses a matching international prefix among default countries' do
    Phonelib.default_country = ['US', 'AU']
    expect(Phonelib.parse('0011' + @destination).e164).to eq('+' + @destination)
  end

  it 'continues to detect plus and double-zero international input' do
    ['+' + @destination, '00' + @destination].each do |input|
      expect(Phonelib.parse(input, 'US').e164).to eq('+' + @destination)
    end
  end

  it 'does not interpret a plus-prefixed number as the origin country IDD' do
    expect(Phonelib.parse('+0011' + @destination, 'AU').valid?).to eq(false)
  end

  context 'with a default country whose international prefix is 00' do
    before { Phonelib.default_country = 'FR' }

    # NC and AD numbers whose digits after 00 also form a valid FR national number
    { 'NC' => :mobile, 'AD' => :fixed_line }.each do |country, type|
      it "reads the digits after 00 as #{country}'s country code, not as a FR number" do
        data = Phonelib.phone_data.fetch(country)
        international = data[:country_code] + data[:types][type][:example_number]
        phone = Phonelib.parse('00' + international)
        expect(phone.country).to eq(country)
        expect(phone.e164).to eq('+' + international)
      end
    end

    it 'does not read an invalid international number as a national number of another country' do
      # a DE mobile one digit short: invalid, but 0049… is also a valid DE national number
      international = '49' + Phonelib.phone_data.fetch('DE')[:types][:mobile][:example_number][0..-2]
      phone = Phonelib.parse('00' + international)
      expect(phone.valid?).to eq(false)
      expect(phone.e164).to eq('+' + international)
    end

    it 'still reads a mistyped national number with an extra leading 0 in the default country' do
      phone = Phonelib.parse('00' + Phonelib.phone_data.fetch('FR')[:types][:mobile][:example_number])
      expect(phone.country).to eq('FR')
      expect(phone.valid?).to eq(true)
    end

    it 'reads the digits after 00 as an international number with the default country passed explicitly' do
      data = Phonelib.phone_data.fetch('AD')
      international = data[:country_code] + data[:types][:fixed_line][:example_number]
      phone = Phonelib.parse('00' + international, 'FR')
      expect(phone.country).to eq('AD')
      expect(phone.e164).to eq('+' + international)
    end
  end

  # TD dials out with 00 or 16, KP with 00 or 99
  { 'TD' => 'TC', 'KP' => 'TJ' }.each do |default_country, country|
    it "does not strip #{default_country}'s other international prefix from the digits after 00" do
      Phonelib.default_country = default_country
      data = Phonelib.phone_data.fetch(country)
      international = data[:country_code] + data[:types][:mobile][:example_number]
      phone = Phonelib.parse('00' + international)
      expect(phone.country).to eq(country)
      expect(phone.e164).to eq('+' + international)
    end
  end

  context 'when neither 00 reading is valid' do
    it 'keeps the possible national reading when the international one is impossible' do
      Phonelib.default_country = 'GB'
      # a JE mobile typed as 0 + 07…: impossible as +77…, possible as GB 07…
      phone = Phonelib.parse('00' + Phonelib.phone_data.fetch('JE')[:types][:mobile][:example_number])
      expect(phone.valid?).to eq(false)
      expect(phone.possible?).to eq(true)
      expect(phone.country).to eq('GB')
    end

    it 'keeps the possible international reading over a possible national one' do
      Phonelib.default_country = 'FR'
      international = '49' + Phonelib.phone_data.fetch('DE')[:types][:mobile][:example_number][0..-2]
      phone = Phonelib.parse('00' + international)
      expect(phone.possible?).to eq(true)
      expect(phone.e164).to eq('+' + international)
    end
  end

  context 'with double_zero_preference set to :national' do
    let(:nc_number) do
      data = Phonelib.phone_data.fetch('NC')
      data[:country_code] + data[:types][:mobile][:example_number]
    end

    before { Phonelib.double_zero_preference = :national }

    it 'prefers a valid national number of the default country' do
      Phonelib.default_country = 'FR'
      phone = Phonelib.parse('00' + nc_number)
      expect(phone.country).to eq('FR')
      expect(phone.e164).to eq('+33' + nc_number)
    end

    it 'prefers a valid national number of the passed country' do
      phone = Phonelib.parse('00' + nc_number, 'FR')
      expect(phone.country).to eq('FR')
      expect(phone.e164).to eq('+33' + nc_number)
    end

    it 'still reads 00 as international without a passed or default country' do
      phone = Phonelib.parse('00' + nc_number)
      expect(phone.country).to eq('NC')
      expect(phone.e164).to eq('+' + nc_number)
    end

    it 'still reads 00 as international when the national reading is not valid' do
      Phonelib.default_country = 'FR'
      phone = Phonelib.parse('00' + @destination)
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('NL')
      expect(phone.e164).to eq('+' + @destination)
    end

    it 'keeps the default country code written after 00' do
      Phonelib.default_country = 'FR'
      mobile = Phonelib.phone_data.fetch('FR')[:types][:mobile][:example_number]
      phone = Phonelib.parse('0033' + mobile)
      expect(phone.country).to eq('FR')
      expect(phone.e164).to eq('+33' + mobile)
    end

    it 'accepts a string' do
      Phonelib.double_zero_preference = 'national'
      expect(Phonelib.double_zero_preference).to eq(:national)
    end
  end

  context 'with double_zero_preference set to :international_only' do
    before do
      Phonelib.double_zero_preference = :international_only
    end

    it 'does not read a truncated international number as national of the passed country' do
      phone = Phonelib.parse('003312345678', 'LU')
      expect(phone.valid?).to eq(false)
      expect(phone.country).not_to eq('LU')
    end

    it 'does not read an invalid international number as national of the default country' do
      Phonelib.default_country = 'FR'
      phone = Phonelib.parse('00612345678')
      expect(phone.valid?).to eq(false)
      expect(phone.e164).to eq('+612345678')
    end

    it 'keeps a truncated international number invalid with a default country' do
      Phonelib.default_country = 'FR'
      expect(Phonelib.parse('003312345678').valid?).to eq(false)
    end

    it 'does not read a national number with an extra 00 in a country whose prefix is 00' do
      Phonelib.default_country = 'FR'
      phone = Phonelib.parse('00' + Phonelib.phone_data.fetch('FR')[:types][:mobile][:example_number])
      expect(phone.valid? && phone.country == 'FR').to eq(false)
    end

    it 'still reads a valid international number' do
      data = Phonelib.phone_data.fetch('AD')
      international = data[:country_code] + data[:types][:fixed_line][:example_number]
      phone = Phonelib.parse('00' + international, 'FR')
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('AD')
      expect(phone.e164).to eq('+' + international)
    end

    it 'still parses a JP national number starting with 00 with a passed country' do
      phone = Phonelib.parse('0066812345', 'JP')
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('JP')
      expect(phone.e164).to eq('+810066812345')
    end

    it 'still parses a JP national number starting with 00 with a default country' do
      Phonelib.default_country = 'JP'
      phone = Phonelib.parse('0066812345')
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('JP')
    end

    it 'keeps the JP national reading among several default countries' do
      Phonelib.default_country = %w[FR JP]
      phone = Phonelib.parse('0066812345')
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('JP')
    end

    it 'accepts a string' do
      Phonelib.double_zero_preference = 'international_only'
      expect(Phonelib.double_zero_preference).to eq(:international_only)
    end
  end

  it 'rejects an unknown double_zero_preference' do
    expect { Phonelib.double_zero_preference = :domestic }.to raise_error(ArgumentError)
    expect(Phonelib.double_zero_preference).to eq(:international)
  end

  it 'retains the country for the all-zero national input from issue 363' do
    expect(Phonelib.parse('0000000000', 'US').possible?).to eq(true)
  end

  context 'national numbers starting with 00' do
    it 'parses a JP toll-free number with an explicit country' do
      ["0037-012-345", "0066-812-345", "0078-512-345", "0037-6123-45678"].each do |input|
        phone = Phonelib.parse(input, 'JP')
        expect(phone.valid?).to eq(true)
        expect(phone.country).to eq('JP')
        expect(phone.type).to eq(:toll_free)
        expect(phone.e164).to eq("+81#{input.gsub(/[^0-9]/, '')}")
        expect(phone.national).to eq(input)
      end
    end

    it 'parses a JP toll-free number with a default country' do
      Phonelib.default_country = 'JP'
      phone = Phonelib.parse('0066812345')
      expect(phone.valid?).to eq(true)
      expect(phone.country).to eq('JP')
    end

    it 'keeps the number invalid without a country' do
      expect(Phonelib.parse('0066812345').valid?).to eq(false)
    end

    it 'keeps the number invalid when it is not national for the passed country' do
      expect(Phonelib.parse('0066812345', 'US').valid?).to eq(false)
    end

    it 'prefers a valid international reading over the national one' do
      phone = Phonelib.parse('00370 611 11 111', 'JP')
      expect(phone.country).to eq('LT')
      expect(phone.e164).to eq('+37061111111')
    end
  end

  describe '#explicit_international_prefix?' do
    # be(true) / be(false) also check that a real boolean is returned
    {
      'a plus' => '+31612345678',
      'a double zero' => '0031612345678',
      'a plus after leading formatting' => ' (+31) 612-345-678',
      'a double zero after leading formatting' => ' (0031) 612-345-678'
    }.each do |description, input|
      it "is true for a number starting with #{description}" do
        expect(Phonelib.parse(input).explicit_international_prefix?).to be(true)
        expect(Phonelib.parse(input, 'NL').explicit_international_prefix?).to be(true)
      end
    end

    {
      'a country code without a prefix' => '31612345678',
      'a national number' => '0612345678',
      'a plus that is not leading' => '31+612345678',
      'only zeros' => '0000000000',
      "another country's dialling prefix" => '01131612345678',
      'an empty string' => '',
      'nil' => nil
    }.each do |description, input|
      it "is false for #{description}" do
        expect(Phonelib.parse(input).explicit_international_prefix?).to be(false)
      end
    end

    it 'does not depend on the number being valid' do
      phone = Phonelib.parse('+3161')
      expect(phone.valid?).to be(false)
      expect(phone.explicit_international_prefix?).to be(true)
    end

    it "is false for the passed country's own dialling prefix not starting with 00" do
      phone = Phonelib.parse('011' + @destination, 'US')
      expect(phone.e164).to eq('+' + @destination)
      expect(phone.explicit_international_prefix?).to be(false)
    end

    it 'is false when a leading 00 is read as part of a national number' do
      expect(Phonelib.parse('0066812345', 'JP').explicit_international_prefix?).to be(false)
      expect(Phonelib.parse('0066812345').explicit_international_prefix?).to be(true)
    end

    it 'follows double_zero_preference when both 00 readings are valid' do
      data = Phonelib.phone_data.fetch('NC')
      input = '00' + data[:country_code] + data[:types][:mobile][:example_number]
      expect(Phonelib.parse(input, 'FR').explicit_international_prefix?).to be(true)

      Phonelib.double_zero_preference = :national
      expect(Phonelib.parse(input, 'FR').explicit_international_prefix?).to be(false)
    end
  end
end
