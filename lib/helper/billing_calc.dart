import 'package:intl/intl.dart';

/// Money helpers shared by Billing and Return Bill.
///
/// Every amount is kept at 2 decimals per line – the same precision the backend works in –
/// so the totals shown on the phone match the totals the server checks payments against.
class BillingCalc {
  static double round2(double n) => (n * 100).roundToDouble() / 100;

  /// GST amounts (taxable value, CGST, SGST, tax) are kept at 4 decimals.
  static double round4(double n) => (n * 10000).roundToDouble() / 10000;

  /// Parses API numbers that may arrive as num, String ("12.50") or null.
  static double toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static double? toDoubleOrNull(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  /// Prices are tax-inclusive: GST is backed OUT of the post-discount net, never added on top.
  /// A counter sale is intra-state, so GST splits into CGST + SGST at half the rate each.
  /// GST amounts are kept at 4 decimals (₹1.05 at 5% → CGST 0.0250 + SGST 0.0250 = 0.0500).
  /// Each half is computed from the exact taxable value, so CGST and SGST are always equal;
  /// the taxable value is then taken as net − tax so the line still adds up exactly to the
  /// tax-inclusive total. The money amounts (gross, discount, total) stay at 2 decimals.
  static LineAmounts lineAmounts({
    required double qty,
    required double price,
    required double discountPercentage,
    required double gstPercentage,
  }) {
    final gross = round2(qty * price);
    final discAmt = round2(gross * discountPercentage / 100);
    final net = round2((gross - discAmt) < 0 ? 0.0 : gross - discAmt);
    final exactTaxable = gstPercentage > 0
        ? net / (1 + gstPercentage / 100)
        : net;
    final cgst = gstPercentage > 0
        ? round4(exactTaxable * (gstPercentage / 2) / 100)
        : 0.0;
    final sgst = cgst;
    final tax = round4(cgst + sgst);
    final taxable = round4(net - tax);
    return LineAmounts(
      gross: gross,
      discount: discAmt,
      total: net,
      taxable: taxable,
      tax: tax,
      cgst: cgst,
      sgst: sgst,
      finalPrice: qty > 0 ? round2(net / qty) : 0,
    );
  }
}

class LineAmounts {
  final double gross;
  final double discount;
  final double total;
  final double taxable;
  final double tax;
  final double cgst;
  final double sgst;
  final double finalPrice;

  const LineAmounts({
    required this.gross,
    required this.discount,
    required this.total,
    required this.taxable,
    required this.tax,
    required this.cgst,
    required this.sgst,
    required this.finalPrice,
  });
}

/// ₹ formatting (Indian grouping: ₹1,23,456.00).
class Money {
  static final NumberFormat _full = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );
  static final NumberFormat _whole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String format(double v) => _full.format(v);

  static final NumberFormat _tax = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 4,
  );

  /// GST amounts (taxable, CGST, SGST) – 4 decimals: ₹0.0250.
  static String tax(double v) => _tax.format(v);

  /// No paise when the amount is whole (₹120 instead of ₹120.00) – for big headline numbers.
  static String smart(double v) =>
      v == v.roundToDouble() ? _whole.format(v) : _full.format(v);

  /// ₹1.2K / ₹3.4L / ₹1.1Cr – for small stat tiles.
  static String compact(double v) {
    final a = v.abs();
    final sign = v < 0 ? '-' : '';
    if (a >= 10000000) return '$sign₹${(a / 10000000).toStringAsFixed(1)}Cr';
    if (a >= 100000) return '$sign₹${(a / 100000).toStringAsFixed(1)}L';
    if (a >= 1000) return '$sign₹${(a / 1000).toStringAsFixed(1)}K';
    return '$sign₹${a.toStringAsFixed(0)}';
  }

  /// 2 → "2", 2.5 → "2.5" (quantities).
  static String qty(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

class BillDateFormat {
  static final DateFormat _dateTime = DateFormat('dd MMM yy, hh:mm a');
  static final DateFormat _date = DateFormat('dd MMM yyyy');
  static final DateFormat _expiry = DateFormat('MM/yy');
  static final DateFormat _api = DateFormat('yyyy-MM-dd');

  static String dateTime(DateTime? d) =>
      d == null ? '—' : _dateTime.format(d.toLocal());
  static String date(DateTime? d) =>
      d == null ? '—' : _date.format(d.toLocal());
  static String expiry(DateTime? d) => d == null ? '—' : _expiry.format(d);
  static String api(DateTime d) => _api.format(d);

  static bool isToday(DateTime? d) {
    if (d == null) return false;
    final l = d.toLocal();
    final n = DateTime.now();
    return l.year == n.year && l.month == n.month && l.day == n.day;
  }
}
