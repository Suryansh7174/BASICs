/// Pure in-memory filter rejecting obvious passwords, OTPs, payment numbers,
/// API keys, and authentication secrets before background routing runs.
class SensitiveDraftFilter {
  static final RegExp _sensitiveSubstringPattern = RegExp(
    r'(password|passcode|passphrase|private[_ -]?key|api[_ -]?key|auth[_ -]?token|totp)',
    caseSensitive: false,
  );

  static final RegExp _sensitiveWordPattern = RegExp(
    r'\b(pin|otp|one[- ]?time\s*(?:code|password|pin)?|cvv|cvc|2fa|secret|bearer)\b',
    caseSensitive: false,
  );

  static final RegExp _tokenPrefixPattern = RegExp(
    r'\b(sk-[A-Za-z0-9]{12,}|AIza[A-Za-z0-9_-]{12,}|ghp_[A-Za-z0-9]{12,}|xox[baprs]-[A-Za-z0-9-]{10,})\b',
  );

  static final RegExp _isolatedAuthCodePattern = RegExp(r'^\d{4,8}$');
  static final RegExp _paymentDigitsPattern = RegExp(r'^(?:\d[ -]?){13,19}$');

  static bool isSensitiveText(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return false;
    if (_isolatedAuthCodePattern.hasMatch(text)) return true;
    if (paymentCheck(text)) return true;
    if (_tokenPrefixPattern.hasMatch(text)) return true;
    if (_sensitiveSubstringPattern.hasMatch(text)) return true;
    if (_sensitiveWordPattern.hasMatch(text)) return true;
    return false;
  }

  static bool paymentCheck(String text) =>
      _paymentDigitsPattern.hasMatch(text);
}
