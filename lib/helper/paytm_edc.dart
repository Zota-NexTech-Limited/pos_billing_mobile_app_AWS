import 'package:flutter/services.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/helper/config.dart';

enum PaytmTxnState { success, failed, pending }

/// What the Paytm machine said about one payment.
class PaytmTxnResult {
  final PaytmTxnState state;
  final String orderId;
  final String txnId; // Paytm's transaction reference (falls back to our order id)
  final String apiMode; // payment_mode sent to our API: 'Card' or 'UPI'
  final String message;
  final Map<String, String> raw;

  const PaytmTxnResult({
    required this.state,
    required this.orderId,
    required this.txnId,
    required this.apiMode,
    required this.message,
    this.raw = const {},
  });

  bool get isSuccess => state == PaytmTxnState.success;
}

/// Paytm all-in-one (EDC) machine – payments and the built-in printer.
///
///  • [Config.isForPaytmDevice]: the app runs on the machine – "paytm_edc" channel in
///    android/.../MainActivity.kt (App Invoke SDK + the machine's printer).
///  • [Config.isPaytmOnlineConnect]: the app runs on a phone and sends Card / UPI to the
///    machine over Bluetooth through Paytm's BT Connect app ("paytm_remote_ecr" channel in
///    android/.../PaytmRemoteEcr.kt).
///
/// [pay] and [status] work the same way for both, so the payment sheet doesn't care which.
class PaytmEdc {
  PaytmEdc._();

  static const MethodChannel _channel = MethodChannel('paytm_edc');
  static const MethodChannel _bt = MethodChannel('paytm_remote_ecr');

  /// Card / UPI go to a separate Paytm machine over Bluetooth –
  /// only when the app is NOT on the machine itself.
  static bool get remote => !Config.isForPaytmDevice && Config.isPaytmOnlineConnect;

  /// Card / UPI are taken on a Paytm machine – the app runs on one, or talks to one over
  /// Bluetooth.
  static bool get enabled => Config.isForPaytmDevice || remote;

  /// Whether Paytm's BT Connect app is installed on this phone – the Account switch
  /// ("Use Paytm machine for Card / UPI") is shown only then.
  static Future<bool> isBtConnectInstalled() async {
    if (Config.isForPaytmDevice) return false;
    try {
      return await _bt.invokeMethod<bool>('available') ?? false;
    } catch (_) {
      return false; // iOS / no plugin
    }
  }

  /// Bluetooth errors where nothing reached the machine – the payment surely didn't happen.
  static const _btNotSentCodes = {'BUSY', 'INVALID_REQUEST', 'NO_MACHINE', 'NOT_CONNECTED'};

  /// Values for the SDK's `payMode` (sent to the Paytm app as `requestPayMode`) that open
  /// its payment screen with only Card / only UPI. Not confirmed by Paytm yet – while null,
  /// the machine shows all its payment options. Fill these in once Paytm confirms them.
  static const String? cardPayMode = null;
  static const String? upiPayMode = null;

  /// The payMode for a Card or UPI payment. Over Bluetooth the machine takes 'CARD' / 'QR'
  /// (UPI is paid by scanning the machine's QR).
  static String? payModeFor({required bool card}) => remote
      ? (card ? 'CARD' : 'QR')
      : (card ? cardPayMode : upiPayMode);

  /// A new order id for one payment attempt – Paytm wants letters / digits only, unique.
  static String newOrderId() => 'POS${DateTime.now().millisecondsSinceEpoch}';

  /// Takes [amount] on the machine (its own payment screen opens). If the machine answers
  /// with an error or an unclear status, the order is looked up once more, so a payment that
  /// went through is never reported as failed.
  /// [payMode] limits the machine's payment screen to one option (see [cardPayMode]).
  static Future<PaytmTxnResult> pay({
    required double amount,
    required String orderId,
    String? payMode,
  }) async {
    if (remote) {
      return _btPay(amount: amount, orderId: orderId, payMode: payMode);
    }
    final paise = (amount * 100).round(); // round: 0.29 * 100 = 28.999…
    PaytmTxnResult first;
    try {
      final res = await _channel.invokeMethod<Map<Object?, Object?>>('sale', {
        'amountInPaise': paise,
        'orderId': orderId,
        if (payMode != null && payMode.isNotEmpty) 'payMode': payMode,
      });
      first = _parse(res, orderId);
    } on PlatformException catch (e) {
      AppLog.d('Paytm sale error: ${e.code} ${e.message}');
      if (e.code == 'BUSY' || e.code == 'INVALID_REQUEST') {
        return _failed(orderId, e.message ?? 'Paytm request failed');
      }
      first = _failed(orderId, e.message ?? 'Payment was not completed');
    } on MissingPluginException {
      return _failed(orderId, 'This device is not a Paytm machine');
    }
    if (first.isSuccess) return first;
    // confirm with the machine before calling it a failure
    final confirmed = await status(orderId);
    if (confirmed.isSuccess) return confirmed;
    return confirmed.state == PaytmTxnState.pending ? confirmed : first;
  }

  /// Looks up a payment by our order id. [payMode] (Bluetooth only) is what was asked for –
  /// used when the machine doesn't say how it was paid.
  static Future<PaytmTxnResult> status(String orderId, {String? payMode}) async {
    if (remote) return _btStatus(orderId, payMode: payMode);
    try {
      final res = await _channel.invokeMethod<Map<Object?, Object?>>('status', {
        'orderId': orderId,
      });
      return _parse(res, orderId);
    } on PlatformException catch (e) {
      AppLog.d('Paytm status error: ${e.code} ${e.message}');
      return PaytmTxnResult(
        state: PaytmTxnState.pending,
        orderId: orderId,
        txnId: orderId,
        apiMode: 'UPI',
        message: e.message ?? "Couldn't check the payment status",
      );
    } on MissingPluginException {
      return _failed(orderId, 'This device is not a Paytm machine');
    }
  }

  /// Prints receipt lines on the machine's printer. Returns an error message, or null.
  static Future<String?> printLines(List<PaytmPrintLine> lines) async {
    try {
      await _channel.invokeMethod('printReceipt', {
        'lines': lines.map((l) => l.toMap()).toList(),
      });
      return null;
    } on PlatformException catch (e) {
      AppLog.d('Paytm print error: ${e.code} ${e.message}');
      return e.message ?? 'Printing failed';
    } on MissingPluginException {
      return 'This device has no Paytm printer';
    }
  }

  // ---------------------------------------------------------------- Bluetooth (ECR) ----

  /// Checks that BT Connect is installed and the machine is connected. Returns an error
  /// message, or null when the machine is ready.
  static Future<String?> checkConnection() async {
    if (!remote) return null;
    try {
      await _bt.invokeMethod('check');
      return null;
    } on PlatformException catch (e) {
      AppLog.d('Paytm ECR check error: ${e.code} ${e.message}');
      return e.message ?? 'Paytm machine is not connected';
    } on MissingPluginException {
      return 'Paytm Bluetooth is not available in this build';
    }
  }

  static Future<PaytmTxnResult> _btPay({
    required double amount,
    required String orderId,
    String? payMode,
  }) async {
    // not connected: say so now, rather than a timeout that looks like an unclear payment
    final notReady = await checkConnection();
    if (notReady != null) return _failed(orderId, notReady);

    final paise = (amount * 100).round(); // round: 0.29 * 100 = 28.999…
    final mode = (payMode == null || payMode.isEmpty) ? 'ALL' : payMode;
    PaytmTxnResult first;
    try {
      final res = await _bt.invokeMethod<Map<Object?, Object?>>('sale', {
        'amountInPaise': paise,
        'orderId': orderId,
        'payMode': mode,
      });
      first = _withMode(_parse(res, orderId), mode);
    } on PlatformException catch (e) {
      AppLog.d('Paytm ECR sale error: ${e.code} ${e.message}');
      if (_btNotSentCodes.contains(e.code)) {
        return _failed(orderId, e.message ?? 'Paytm request failed');
      }
      first = _failed(orderId, e.message ?? 'Payment was not completed');
    } on MissingPluginException {
      return _failed(orderId, 'Paytm Bluetooth is not available in this build');
    }
    if (first.isSuccess) return first;
    // confirm with the machine before calling it a failure
    final confirmed = await _btStatus(orderId, payMode: mode);
    if (confirmed.isSuccess) return confirmed;
    return confirmed.state == PaytmTxnState.pending ? confirmed : first;
  }

  static Future<PaytmTxnResult> _btStatus(String orderId, {String? payMode}) async {
    try {
      final res = await _bt.invokeMethod<Map<Object?, Object?>>('status', {
        'orderId': orderId,
      });
      return _withMode(_parse(res, orderId), payMode);
    } on PlatformException catch (e) {
      AppLog.d('Paytm ECR status error: ${e.code} ${e.message}');
      return PaytmTxnResult(
        state: PaytmTxnState.pending,
        orderId: orderId,
        txnId: orderId,
        apiMode: _apiModeOf(payMode),
        message: e.message ?? "Couldn't check the payment status",
      );
    } on MissingPluginException {
      return _failed(orderId, 'Paytm Bluetooth is not available in this build');
    }
  }

  /// When the machine didn't say how it was paid, record what was asked for.
  static PaytmTxnResult _withMode(PaytmTxnResult r, String? payMode) {
    final reported = (r.raw['payMode'] ?? '').trim();
    if (reported.isNotEmpty || payMode == null) return r;
    return PaytmTxnResult(
      state: r.state,
      orderId: r.orderId,
      txnId: r.txnId,
      apiMode: _apiModeOf(payMode),
      message: r.message,
      raw: r.raw,
    );
  }

  static String _apiModeOf(String? payMode) =>
      (payMode ?? '').toUpperCase() == 'CARD' ? 'Card' : 'UPI';

  static PaytmTxnResult _failed(String orderId, String message) => PaytmTxnResult(
    state: PaytmTxnState.failed,
    orderId: orderId,
    txnId: orderId,
    apiMode: 'UPI',
    message: message,
  );

  /// The SDK hands back the machine's response as a flat string map. Keys are matched
  /// loosely (case-insensitive, a few known spellings) so a small change on Paytm's side
  /// doesn't turn a paid order into a failure.
  static PaytmTxnResult _parse(Map<Object?, Object?>? res, String orderId) {
    final data = <String, String>{};
    final inner = res?['responseData'];
    if (inner is Map) {
      inner.forEach((k, v) => data['$k'] = '${v ?? ''}');
    }
    AppLog.d('Paytm response: $data');
    String pick(List<String> keys) {
      final lower = {for (final e in data.entries) e.key.toLowerCase(): e.value};
      for (final k in keys) {
        final v = lower[k.toLowerCase()]?.trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      return '';
    }

    final status = pick(['status', 'txnStatus', 'resultStatus', 'transactionStatus']).toUpperCase();
    // NO_TXN: Paytm has no transaction for this order id – nothing was charged.
    final state = status.contains('SUCCESS')
        ? PaytmTxnState.success
        : (status.contains('FAIL') ||
              status.contains('CANCEL') ||
              status.contains('DECLINE') ||
              status.contains('NO_TXN') ||
              status.contains('NOT_FOUND'))
        ? PaytmTxnState.failed
        : PaytmTxnState.pending;
    final mode = pick(['payMode', 'paymentMode', 'payMethod', 'paymentType']).toUpperCase();
    final apiMode = mode.contains('UPI') || mode.contains('QR') || mode.contains('WALLET')
        ? 'UPI'
        : (mode.contains('CARD') || mode == 'CC' || mode == 'DC' || mode.contains('EMI'))
        ? 'Card'
        : 'UPI';
    final txnId = pick(['acquirementId', 'txnId', 'transactionId', 'rrn', 'bankTxnId', 'orderId']);
    final message = pick([
      'statusMessage',
      'responseMessage',
      'resultMsg',
      'message',
      'error_message',
      'errorMessage',
    ]);
    return PaytmTxnResult(
      state: state,
      orderId: orderId,
      txnId: txnId.isEmpty ? orderId : txnId,
      apiMode: apiMode,
      message: message.isNotEmpty
          ? message
          : switch (state) {
              PaytmTxnState.success => 'Payment received',
              PaytmTxnState.failed => status.contains('NO_TXN')
                  ? 'Payment was not completed on the machine'
                  : 'Payment failed',
              PaytmTxnState.pending => 'Payment status is not confirmed yet',
            },
      raw: data,
    );
  }
}

/// One printed line: [left] alone (aligned by [align]), or [left] … [right] on one row.
class PaytmPrintLine {
  final String left;
  final String? right;
  final bool bold;
  final String size; // 'small' | 'normal' | 'big'
  final String align; // 'left' | 'center' | 'right'

  const PaytmPrintLine(
    this.left, {
    this.right,
    this.bold = false,
    this.size = 'normal',
    this.align = 'left',
  });

  Map<String, Object?> toMap() => {
    'left': left,
    if (right != null) 'right': right,
    'bold': bold,
    'size': size,
    'align': align,
  };
}
