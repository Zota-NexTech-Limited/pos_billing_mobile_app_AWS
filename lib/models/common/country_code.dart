class CountryCode {
  final String isoCode;
  final String name;
  final String dialCode;
  final String flag;

  const CountryCode({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.flag,
  });

  /// Only India for now – add more countries here later.
  static const List<CountryCode> all = [
    CountryCode(isoCode: 'IN', name: 'India', dialCode: '+91', flag: '🇮🇳'),
  ];

  static const CountryCode india = CountryCode(
    isoCode: 'IN',
    name: 'India',
    dialCode: '+91',
    flag: '🇮🇳',
  );

  static CountryCode byIso(String? iso) =>
      all.firstWhere((c) => c.isoCode == iso, orElse: () => india);
}
