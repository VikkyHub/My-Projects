/// Build-time configuration. Override with --dart-define, e.g.
///   flutter run --dart-define=API_BASE_URL=https://api.speakeasy.app
class AppConfig {
  const AppConfig._();

  /// Backend base URL. 10.0.2.2 is the host machine from the Android emulator.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5080');

  /// AdMob unit ids. Defaults are Google's official TEST ids — replace them
  /// for release builds (never click your own live ads).
  static const bannerAdUnitId =
      String.fromEnvironment('ADMOB_BANNER_ID', defaultValue: 'ca-app-pub-3940256099942544/6300978111');
  static const interstitialAdUnitId =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ID', defaultValue: 'ca-app-pub-3940256099942544/1033173712');

  static const adsEnabled = bool.fromEnvironment('ADS_ENABLED', defaultValue: true);

  /// Speech locale. en-IN recognises Indian-accented English far better than en-US.
  static const speechLocale = 'en_IN';
  static const ttsLanguage = 'en-IN';
}
