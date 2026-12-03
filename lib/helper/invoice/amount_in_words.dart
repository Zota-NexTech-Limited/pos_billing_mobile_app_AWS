/// Indian-system amount in words, for invoices.
///
///   AmountInWords.rupees(1234.5) → "Rupees One Thousand Two Hundred Thirty Four and Fifty Paise Only"
class AmountInWords {
  AmountInWords._();

  static const List<String> _ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];

  static const List<String> _tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  static String rupees(double amount) {
    final totalPaise = (amount.abs() * 100).round();
    final rupees = totalPaise ~/ 100;
    final paise = totalPaise % 100;

    final rupeeWords = rupees == 0 ? 'Zero' : _number(rupees);
    final buffer = StringBuffer('Rupees $rupeeWords');
    if (paise > 0) buffer.write(' and ${_belowHundred(paise)} Paise');
    buffer.write(' Only');
    return buffer.toString();
  }

  /// 1,23,45,678 → crore / lakh / thousand / hundred.
  static String _number(int n) {
    final parts = <String>[];
    final crore = n ~/ 10000000;
    n %= 10000000;
    final lakh = n ~/ 100000;
    n %= 100000;
    final thousand = n ~/ 1000;
    n %= 1000;
    final hundred = n ~/ 100;
    final rest = n % 100;

    if (crore > 0) parts.add('${_number(crore)} Crore');
    if (lakh > 0) parts.add('${_belowHundred(lakh)} Lakh');
    if (thousand > 0) parts.add('${_belowHundred(thousand)} Thousand');
    if (hundred > 0) parts.add('${_ones[hundred]} Hundred');
    if (rest > 0) parts.add(_belowHundred(rest));
    return parts.join(' ');
  }

  static String _belowHundred(int n) {
    if (n < 20) return _ones[n];
    final t = _tens[n ~/ 10];
    final o = _ones[n % 10];
    return o.isEmpty ? t : '$t $o';
  }
}
