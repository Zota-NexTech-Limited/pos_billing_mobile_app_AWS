import 'dart:io';

/// API base URL and the signed-in session.
///
/// The session fields are written only by [SessionStore] (login, restore, sign-out) and read
/// everywhere else – nothing else should assign them.
class Config {
  Config._();

  static String url = "https://dyvq5c74epxx1.cloudfront.net/api";

  /// true = build for a Paytm all-in-one (EDC) machine: the payment sheet offers only Cash and
  /// Online (Online opens the machine's own payment screen), refunds are cash only, and the
  /// receipt prints on the machine's printer once a bill is paid. false = the normal app.
  static const bool isForPaytmDevice = false;

  /// true = the app runs on a normal phone / tablet and Card / UPI payments are sent to a
  /// separate Paytm machine over Bluetooth (needs Paytm's "BT Connect" app on this phone,
  /// connected to the machine). Works only when [isForPaytmDevice] is false.
  ///
  /// Set by the cashier in Account → "Use Paytm machine for Card / UPI" (shown only when
  /// BT Connect is installed). Saved by SessionStore until logout; off by default.
  static bool isPaytmOnlineConnect = false;

  // "Bearer <token>" – set by SessionStore after login (empty = signed out).
  static String accessToken = "";
  static String userName = "";
  static String userId = "";
  static String userEmail = "";
  static String userPhoneNumber = "";
  static String userRole = "";

  // Active store (warehouse) the session is bound to.
  static String warehouseId = "";
  static String warehouseName = "";
  static String warehouseCode = "";

  /// Plain JSON headers – login and public third-party APIs (never carries the token).
  static Map<String, String> headers() {
    return {HttpHeaders.contentTypeHeader: "application/json"};
  }

  /// JSON headers with the bearer token – every call to our own API.
  static Map<String, String> authHeaders() {
    return {
      HttpHeaders.contentTypeHeader: "application/json",
      "Authorization": Config.accessToken,
    };
  }
}
