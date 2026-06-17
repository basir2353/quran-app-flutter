/// Signup OTP demo / QA behavior (compile-time flags).
///
/// When [usePasswordDemoBypass] is true, after sign up the OTP screen calls
/// `POST /api/auth/verify-signup-demo` with the account password instead of
/// checking the emailed OTP. The user may still enter **any 6 digits** in the
/// OTP field (same UI as production). The server must set
/// `ALLOW_SIGNUP_OTP_DEMO=true` for that route to exist.
///
/// Build a strict store build with:
/// `flutter build apk --dart-define=DEMO_SIGNUP_ANY_OTP=false`
class DemoOtpConfig {
  DemoOtpConfig._();

  /// Default `true` so demo APKs work once the backend enables the demo route.
  static const bool usePasswordDemoBypass = bool.fromEnvironment(
    'DEMO_SIGNUP_ANY_OTP',
    defaultValue: true,
  );

  /// Pre-filled test OTP; backend accepts `123456` and `000000` when demo flags are on.
  static const String defaultStaticOtp = '123456';
}
