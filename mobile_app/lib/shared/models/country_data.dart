// ==============================================================================
// SAFIPAY WORLD COUNTRIES REGISTRY (ALL ISO-3166 COUNTRIES + DIAL CODES)
// File: lib/shared/models/country_data.dart
// ==============================================================================

class CountryInfo {
  final String name;
  final String iso2;
  final String dialCode;

  const CountryInfo({
    required this.name,
    required this.iso2,
    required this.dialCode,
  });

  String get flagAsset => 'assets/flags/${iso2.toLowerCase()}.svg';
}

class WorldCountries {
  WorldCountries._();

  static CountryInfo byIso2(String code) {
    final upper = code.toUpperCase();
    return all.firstWhere(
      (c) => c.iso2 == upper,
      orElse: () => all.first,
    );
  }

  /// Resolve an international E.164 number to the most specific calling-code
  /// match. Residence country is only a fallback when the number is local.
  static CountryInfo? byPhoneNumber(String phone) {
    final trimmed = phone.trim();
    if (!trimmed.startsWith('+') && !trimmed.startsWith('00')) return null;
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    final matches = all.where((country) {
      final dialDigits = country.dialCode.replaceAll(RegExp(r'[^0-9]'), '');
      return dialDigits.isNotEmpty && digits.startsWith(dialDigits);
    }).toList()
      ..sort((a, b) => b.dialCode
          .replaceAll(RegExp(r'[^0-9]'), '')
          .length
          .compareTo(a.dialCode.replaceAll(RegExp(r'[^0-9]'), '').length));
    if (matches.isEmpty) return null;
    // +1 is shared by the NANP. Its subregion prefixes are longer entries in
    // this list; the remaining +1 numbers are shown as Canada by default.
    return matches.first;
  }

  static const List<CountryInfo> all = [
    CountryInfo(name: 'Afghanistan', iso2: 'AF', dialCode: '+93'),
    CountryInfo(name: 'Albania', iso2: 'AL', dialCode: '+355'),
    CountryInfo(name: 'Algeria', iso2: 'DZ', dialCode: '+213'),
    CountryInfo(name: 'Andorra', iso2: 'AD', dialCode: '+376'),
    CountryInfo(name: 'Angola', iso2: 'AO', dialCode: '+244'),
    CountryInfo(name: 'Antigua and Barbuda', iso2: 'AG', dialCode: '+1-268'),
    CountryInfo(name: 'Argentina', iso2: 'AR', dialCode: '+54'),
    CountryInfo(name: 'Armenia', iso2: 'AM', dialCode: '+374'),
    CountryInfo(name: 'Australia', iso2: 'AU', dialCode: '+61'),
    CountryInfo(name: 'Austria', iso2: 'AT', dialCode: '+43'),
    CountryInfo(name: 'Azerbaijan', iso2: 'AZ', dialCode: '+994'),
    CountryInfo(name: 'Bahamas', iso2: 'BS', dialCode: '+1-242'),
    CountryInfo(name: 'Bahrain', iso2: 'BH', dialCode: '+973'),
    CountryInfo(name: 'Bangladesh', iso2: 'BD', dialCode: '+880'),
    CountryInfo(name: 'Barbados', iso2: 'BB', dialCode: '+1-246'),
    CountryInfo(name: 'Belarus', iso2: 'BY', dialCode: '+375'),
    CountryInfo(name: 'Belgium', iso2: 'BE', dialCode: '+32'),
    CountryInfo(name: 'Belize', iso2: 'BZ', dialCode: '+501'),
    CountryInfo(name: 'Benin', iso2: 'BJ', dialCode: '+229'),
    CountryInfo(name: 'Bhutan', iso2: 'BT', dialCode: '+975'),
    CountryInfo(name: 'Bolivia', iso2: 'BO', dialCode: '+591'),
    CountryInfo(name: 'Bosnia and Herzegovina', iso2: 'BA', dialCode: '+387'),
    CountryInfo(name: 'Botswana', iso2: 'BW', dialCode: '+267'),
    CountryInfo(name: 'Brazil', iso2: 'BR', dialCode: '+55'),
    CountryInfo(name: 'Brunei', iso2: 'BN', dialCode: '+673'),
    CountryInfo(name: 'Bulgaria', iso2: 'BG', dialCode: '+359'),
    CountryInfo(name: 'Burkina Faso', iso2: 'BF', dialCode: '+226'),
    CountryInfo(name: 'Burundi', iso2: 'BI', dialCode: '+257'),
    CountryInfo(name: 'Cambodia', iso2: 'KH', dialCode: '+855'),
    CountryInfo(name: 'Cameroon', iso2: 'CM', dialCode: '+237'),
    CountryInfo(name: 'Canada', iso2: 'CA', dialCode: '+1'),
    CountryInfo(name: 'Cape Verde', iso2: 'CV', dialCode: '+238'),
    CountryInfo(name: 'Central African Republic', iso2: 'CF', dialCode: '+236'),
    CountryInfo(name: 'Chad', iso2: 'TD', dialCode: '+235'),
    CountryInfo(name: 'Chile', iso2: 'CL', dialCode: '+56'),
    CountryInfo(name: 'China', iso2: 'CN', dialCode: '+86'),
    CountryInfo(name: 'Colombia', iso2: 'CO', dialCode: '+57'),
    CountryInfo(name: 'Comoros', iso2: 'KM', dialCode: '+269'),
    CountryInfo(name: 'Congo (Republic)', iso2: 'CG', dialCode: '+242'),
    CountryInfo(name: 'Congo (DRC)', iso2: 'CD', dialCode: '+243'),
    CountryInfo(name: 'Costa Rica', iso2: 'CR', dialCode: '+506'),
    CountryInfo(name: 'Croatia', iso2: 'HR', dialCode: '+385'),
    CountryInfo(name: 'Cuba', iso2: 'CU', dialCode: '+53'),
    CountryInfo(name: 'Cyprus', iso2: 'CY', dialCode: '+357'),
    CountryInfo(name: 'Czech Republic', iso2: 'CZ', dialCode: '+420'),
    CountryInfo(name: 'Denmark', iso2: 'DK', dialCode: '+45'),
    CountryInfo(name: 'Djibouti', iso2: 'DJ', dialCode: '+253'),
    CountryInfo(name: 'Dominica', iso2: 'DM', dialCode: '+1-767'),
    CountryInfo(name: 'Dominican Republic', iso2: 'DO', dialCode: '+1-809'),
    CountryInfo(name: 'Ecuador', iso2: 'EC', dialCode: '+593'),
    CountryInfo(name: 'Egypt', iso2: 'EG', dialCode: '+20'),
    CountryInfo(name: 'El Salvador', iso2: 'SV', dialCode: '+503'),
    CountryInfo(name: 'Equatorial Guinea', iso2: 'GQ', dialCode: '+240'),
    CountryInfo(name: 'Eritrea', iso2: 'ER', dialCode: '+291'),
    CountryInfo(name: 'Estonia', iso2: 'EE', dialCode: '+372'),
    CountryInfo(name: 'Eswatini', iso2: 'SZ', dialCode: '+268'),
    CountryInfo(name: 'Ethiopia', iso2: 'ET', dialCode: '+251'),
    CountryInfo(name: 'Fiji', iso2: 'FJ', dialCode: '+679'),
    CountryInfo(name: 'Finland', iso2: 'FI', dialCode: '+358'),
    CountryInfo(name: 'France', iso2: 'FR', dialCode: '+33'),
    CountryInfo(name: 'Gabon', iso2: 'GA', dialCode: '+241'),
    CountryInfo(name: 'Gambia', iso2: 'GM', dialCode: '+220'),
    CountryInfo(name: 'Georgia', iso2: 'GE', dialCode: '+995'),
    CountryInfo(name: 'Germany', iso2: 'DE', dialCode: '+49'),
    CountryInfo(name: 'Ghana', iso2: 'GH', dialCode: '+233'),
    CountryInfo(name: 'Greece', iso2: 'GR', dialCode: '+30'),
    CountryInfo(name: 'Grenada', iso2: 'GD', dialCode: '+1-473'),
    CountryInfo(name: 'Guatemala', iso2: 'GT', dialCode: '+502'),
    CountryInfo(name: 'Guinea', iso2: 'GN', dialCode: '+224'),
    CountryInfo(name: 'Guinea-Bissau', iso2: 'GW', dialCode: '+245'),
    CountryInfo(name: 'Guyana', iso2: 'GY', dialCode: '+592'),
    CountryInfo(name: 'Haiti', iso2: 'HT', dialCode: '+509'),
    CountryInfo(name: 'Honduras', iso2: 'HN', dialCode: '+504'),
    CountryInfo(name: 'Hong Kong', iso2: 'HK', dialCode: '+852'),
    CountryInfo(name: 'Hungary', iso2: 'HU', dialCode: '+36'),
    CountryInfo(name: 'Iceland', iso2: 'IS', dialCode: '+354'),
    CountryInfo(name: 'India', iso2: 'IN', dialCode: '+91'),
    CountryInfo(name: 'Indonesia', iso2: 'ID', dialCode: '+62'),
    CountryInfo(name: 'Iran', iso2: 'IR', dialCode: '+98'),
    CountryInfo(name: 'Iraq', iso2: 'IQ', dialCode: '+964'),
    CountryInfo(name: 'Ireland', iso2: 'IE', dialCode: '+353'),
    CountryInfo(name: 'Israel', iso2: 'IL', dialCode: '+972'),
    CountryInfo(name: 'Italy', iso2: 'IT', dialCode: '+39'),
    CountryInfo(name: 'Ivory Coast', iso2: 'CI', dialCode: '+225'),
    CountryInfo(name: 'Jamaica', iso2: 'JM', dialCode: '+1-876'),
    CountryInfo(name: 'Japan', iso2: 'JP', dialCode: '+81'),
    CountryInfo(name: 'Jordan', iso2: 'JO', dialCode: '+962'),
    CountryInfo(name: 'Kazakhstan', iso2: 'KZ', dialCode: '+7'),
    CountryInfo(name: 'Kenya', iso2: 'KE', dialCode: '+254'),
    CountryInfo(name: 'Kiribati', iso2: 'KI', dialCode: '+686'),
    CountryInfo(name: 'Kuwait', iso2: 'KW', dialCode: '+965'),
    CountryInfo(name: 'Kyrgyzstan', iso2: 'KG', dialCode: '+996'),
    CountryInfo(name: 'Laos', iso2: 'LA', dialCode: '+856'),
    CountryInfo(name: 'Latvia', iso2: 'LV', dialCode: '+371'),
    CountryInfo(name: 'Lebanon', iso2: 'LB', dialCode: '+961'),
    CountryInfo(name: 'Lesotho', iso2: 'LS', dialCode: '+266'),
    CountryInfo(name: 'Liberia', iso2: 'LR', dialCode: '+231'),
    CountryInfo(name: 'Libya', iso2: 'LY', dialCode: '+218'),
    CountryInfo(name: 'Liechtenstein', iso2: 'LI', dialCode: '+423'),
    CountryInfo(name: 'Lithuania', iso2: 'LT', dialCode: '+370'),
    CountryInfo(name: 'Luxembourg', iso2: 'LU', dialCode: '+352'),
    CountryInfo(name: 'Madagascar', iso2: 'MG', dialCode: '+261'),
    CountryInfo(name: 'Malawi', iso2: 'MW', dialCode: '+265'),
    CountryInfo(name: 'Malaysia', iso2: 'MY', dialCode: '+60'),
    CountryInfo(name: 'Maldives', iso2: 'MV', dialCode: '+960'),
    CountryInfo(name: 'Mali', iso2: 'ML', dialCode: '+223'),
    CountryInfo(name: 'Malta', iso2: 'MT', dialCode: '+356'),
    CountryInfo(name: 'Marshall Islands', iso2: 'MH', dialCode: '+692'),
    CountryInfo(name: 'Mauritania', iso2: 'MR', dialCode: '+222'),
    CountryInfo(name: 'Mauritius', iso2: 'MU', dialCode: '+230'),
    CountryInfo(name: 'Mexico', iso2: 'MX', dialCode: '+52'),
    CountryInfo(name: 'Micronesia', iso2: 'FM', dialCode: '+691'),
    CountryInfo(name: 'Moldova', iso2: 'MD', dialCode: '+373'),
    CountryInfo(name: 'Monaco', iso2: 'MC', dialCode: '+377'),
    CountryInfo(name: 'Mongolia', iso2: 'MN', dialCode: '+976'),
    CountryInfo(name: 'Montenegro', iso2: 'ME', dialCode: '+382'),
    CountryInfo(name: 'Morocco', iso2: 'MA', dialCode: '+212'),
    CountryInfo(name: 'Mozambique', iso2: 'MZ', dialCode: '+258'),
    CountryInfo(name: 'Myanmar', iso2: 'MM', dialCode: '+95'),
    CountryInfo(name: 'Namibia', iso2: 'NA', dialCode: '+264'),
    CountryInfo(name: 'Nauru', iso2: 'NR', dialCode: '+674'),
    CountryInfo(name: 'Nepal', iso2: 'NP', dialCode: '+977'),
    CountryInfo(name: 'Netherlands', iso2: 'NL', dialCode: '+31'),
    CountryInfo(name: 'New Zealand', iso2: 'NZ', dialCode: '+64'),
    CountryInfo(name: 'Nicaragua', iso2: 'NI', dialCode: '+505'),
    CountryInfo(name: 'Niger', iso2: 'NE', dialCode: '+227'),
    CountryInfo(name: 'Nigeria', iso2: 'NG', dialCode: '+234'),
    CountryInfo(name: 'North Korea', iso2: 'KP', dialCode: '+850'),
    CountryInfo(name: 'North Macedonia', iso2: 'MK', dialCode: '+389'),
    CountryInfo(name: 'Norway', iso2: 'NO', dialCode: '+47'),
    CountryInfo(name: 'Oman', iso2: 'OM', dialCode: '+968'),
    CountryInfo(name: 'Pakistan', iso2: 'PK', dialCode: '+92'),
    CountryInfo(name: 'Palau', iso2: 'PW', dialCode: '+680'),
    CountryInfo(name: 'Palestine', iso2: 'PS', dialCode: '+970'),
    CountryInfo(name: 'Panama', iso2: 'PA', dialCode: '+507'),
    CountryInfo(name: 'Papua New Guinea', iso2: 'PG', dialCode: '+675'),
    CountryInfo(name: 'Paraguay', iso2: 'PY', dialCode: '+595'),
    CountryInfo(name: 'Peru', iso2: 'PE', dialCode: '+51'),
    CountryInfo(name: 'Philippines', iso2: 'PH', dialCode: '+63'),
    CountryInfo(name: 'Poland', iso2: 'PL', dialCode: '+48'),
    CountryInfo(name: 'Portugal', iso2: 'PT', dialCode: '+351'),
    CountryInfo(name: 'Qatar', iso2: 'QA', dialCode: '+974'),
    CountryInfo(name: 'Romania', iso2: 'RO', dialCode: '+40'),
    CountryInfo(name: 'Russia', iso2: 'RU', dialCode: '+7'),
    CountryInfo(name: 'Rwanda', iso2: 'RW', dialCode: '+250'),
    CountryInfo(name: 'Saint Kitts and Nevis', iso2: 'KN', dialCode: '+1-869'),
    CountryInfo(name: 'Saint Lucia', iso2: 'LC', dialCode: '+1-758'),
    CountryInfo(
        name: 'Saint Vincent and the Grenadines',
        iso2: 'VC',
        dialCode: '+1-784'),
    CountryInfo(name: 'Samoa', iso2: 'WS', dialCode: '+685'),
    CountryInfo(name: 'San Marino', iso2: 'SM', dialCode: '+378'),
    CountryInfo(name: 'Sao Tome and Principe', iso2: 'ST', dialCode: '+239'),
    CountryInfo(name: 'Saudi Arabia', iso2: 'SA', dialCode: '+966'),
    CountryInfo(name: 'Senegal', iso2: 'SN', dialCode: '+221'),
    CountryInfo(name: 'Serbia', iso2: 'RS', dialCode: '+381'),
    CountryInfo(name: 'Seychelles', iso2: 'SC', dialCode: '+248'),
    CountryInfo(name: 'Sierra Leone', iso2: 'SL', dialCode: '+232'),
    CountryInfo(name: 'Singapore', iso2: 'SG', dialCode: '+65'),
    CountryInfo(name: 'Slovakia', iso2: 'SK', dialCode: '+421'),
    CountryInfo(name: 'Slovenia', iso2: 'SI', dialCode: '+386'),
    CountryInfo(name: 'Solomon Islands', iso2: 'SB', dialCode: '+677'),
    CountryInfo(name: 'Somalia', iso2: 'SO', dialCode: '+252'),
    CountryInfo(name: 'South Africa', iso2: 'ZA', dialCode: '+27'),
    CountryInfo(name: 'South Korea', iso2: 'KR', dialCode: '+82'),
    CountryInfo(name: 'South Sudan', iso2: 'SS', dialCode: '+211'),
    CountryInfo(name: 'Spain', iso2: 'ES', dialCode: '+34'),
    CountryInfo(name: 'Sri Lanka', iso2: 'LK', dialCode: '+94'),
    CountryInfo(name: 'Sudan', iso2: 'SD', dialCode: '+249'),
    CountryInfo(name: 'Suriname', iso2: 'SR', dialCode: '+597'),
    CountryInfo(name: 'Sweden', iso2: 'SE', dialCode: '+46'),
    CountryInfo(name: 'Switzerland', iso2: 'CH', dialCode: '+41'),
    CountryInfo(name: 'Syria', iso2: 'SY', dialCode: '+963'),
    CountryInfo(name: 'Taiwan', iso2: 'TW', dialCode: '+886'),
    CountryInfo(name: 'Tajikistan', iso2: 'TJ', dialCode: '+992'),
    CountryInfo(name: 'Tanzania', iso2: 'TZ', dialCode: '+255'),
    CountryInfo(name: 'Thailand', iso2: 'TH', dialCode: '+66'),
    CountryInfo(name: 'Timor-Leste', iso2: 'TL', dialCode: '+670'),
    CountryInfo(name: 'Togo', iso2: 'TG', dialCode: '+228'),
    CountryInfo(name: 'Tonga', iso2: 'TO', dialCode: '+676'),
    CountryInfo(name: 'Trinidad and Tobago', iso2: 'TT', dialCode: '+1-868'),
    CountryInfo(name: 'Tunisia', iso2: 'TN', dialCode: '+216'),
    CountryInfo(name: 'Turkey', iso2: 'TR', dialCode: '+90'),
    CountryInfo(name: 'Turkmenistan', iso2: 'TM', dialCode: '+993'),
    CountryInfo(name: 'Tuvalu', iso2: 'TV', dialCode: '+688'),
    CountryInfo(name: 'Uganda', iso2: 'UG', dialCode: '+256'),
    CountryInfo(name: 'Ukraine', iso2: 'UA', dialCode: '+380'),
    CountryInfo(name: 'United Arab Emirates', iso2: 'AE', dialCode: '+971'),
    CountryInfo(name: 'United Kingdom', iso2: 'GB', dialCode: '+44'),
    CountryInfo(name: 'United States', iso2: 'US', dialCode: '+1'),
    CountryInfo(name: 'Uruguay', iso2: 'UY', dialCode: '+598'),
    CountryInfo(name: 'Uzbekistan', iso2: 'UZ', dialCode: '+998'),
    CountryInfo(name: 'Vanuatu', iso2: 'VU', dialCode: '+678'),
    CountryInfo(name: 'Vatican City', iso2: 'VA', dialCode: '+379'),
    CountryInfo(name: 'Venezuela', iso2: 'VE', dialCode: '+58'),
    CountryInfo(name: 'Vietnam', iso2: 'VN', dialCode: '+84'),
    CountryInfo(name: 'Yemen', iso2: 'YE', dialCode: '+967'),
    CountryInfo(name: 'Zambia', iso2: 'ZM', dialCode: '+260'),
    CountryInfo(name: 'Zimbabwe', iso2: 'ZW', dialCode: '+263'),
  ];
}
