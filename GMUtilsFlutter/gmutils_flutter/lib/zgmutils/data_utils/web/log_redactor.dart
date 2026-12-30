///Hides passwords, OTP codes and tokens from the logs of all endpoints.
class LogRedactor {
  LogRedactor._();

  static const String mask = '***';

  static const Set<String> _secretKeys = {
    'authorization',
    'cookie',
    'set-cookie',
    'password',
    'currentpassword',
    'oldpassword',
    'newpassword',
    'confirmpassword',
    'token',
    'accesstoken',
    'access_token',
    'refreshtoken',
    'refresh_token',
    'firebasetoken',
    'code',
    'otp',
  };

  static bool isSecret(Object? key) =>
      _secretKeys.contains('$key'.toLowerCase());

  static Map<String, String> headers(Map<String, String> headers) =>
      headers.map((k, v) => MapEntry(k, isSecret(k) ? mask : v));

  //"key": "text" | "key": 123  (the closing quote is optional: cut-off texts)
  static final RegExp _jsonSecret = RegExp(
    '"(${_secretKeys.map(RegExp.escape).join('|')})"\\s*:\\s*'
    r'(?:"(?:\\.|[^"\\])*"?|[^\s,}\]"\[{]+)',
    caseSensitive: false,
  );

  ///[text] is a response body
  static String text(String text) => text.replaceAllMapped(
        _jsonSecret,
        (m) => '"${m[1]}":"$mask"',
      );
}
