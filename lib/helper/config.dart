import 'dart:io';

class Config {
  static String googleApiKey = 'AIzaSyC3SiXSMHfbKuo_a9FNO-XUQKApFOtupWc';
  static double latitude = 0.0;
  static double longitude = 0.0;
  static String mapLocation = "";
  static String sessionCookie = "";

  static String fcmToken = "";

  static String url = "https://dyvq5c74epxx1.cloudfront.net/api";
  // TODO: replace with the token from the login API once login is integrated.
  static String accessToken =
      "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJhMzFhYmIwOC1kNmVmLTQyY2UtYTlkZS01YTllNzBjZWZjYzAiLCJ3aWQiOiI2Y2U5NmQ3Mi1jNjc4LTRhOWQtYTY0YS05N2Q2N2M0MGZhMDQiLCJpYXQiOjE3OTYxMDM1MDEsImV4cCI6MTc5ODY5NTUwMX0.829nZfg9Z6MApUiYVHz70QHggl5JP4bByeA6Sgh0rgw";
  static String userName = "";
  static String userId = "";
  static String userEmail = "";
  static String userPhoneNumber = "";
  static String userCode = "";
  // Active store (warehouse). Empty → read from the token's `wid` claim (see AppSession).
  static String warehouseId = "";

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