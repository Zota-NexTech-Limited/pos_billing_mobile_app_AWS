import 'dart:io';

class Config {
  static String googleApiKey = 'AIzaSyC3SiXSMHfbKuo_a9FNO-XUQKApFOtupWc';
  static double latitude = 0.0;
  static double longitude = 0.0;
  static String mapLocation = "";
  static String sessionCookie = "";

  static String fcmToken = "";

  static String url = "https://dyvq5c74epxx1.cloudfront.net/api";
  // "Bearer <token>" – set by SessionStore after login (empty = signed out).
  static String accessToken = "";
  static String userName = "";
  static String userId = "";
  static String userEmail = "";
  static String userPhoneNumber = "";
  static String userCode = "";
  static String userRole = "";
  // Active store (warehouse) the session is bound to. Empty = back-office login (no store).
  static String warehouseId = "";
  static String warehouseName = "";
  static String warehouseCode = "";

  static Map<String, String> headers(){
    return {
      HttpHeaders.contentTypeHeader : "application/json",
    };
  }

  static Map<String, String> authHeaders() {
    return {
      HttpHeaders.contentTypeHeader: "application/json",
      "Authorization" :Config.accessToken
    };
  }
}