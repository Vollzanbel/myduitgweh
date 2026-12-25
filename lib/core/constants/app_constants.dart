class AppConstants {
  AppConstants._();

  static const String appName = 'MyDuitGweh';

  /// Benar pada APK yang dibangun GitHub tanpa kunci rilis. APK itu tidak bisa
  /// diperbarui. Lihat docs/PANDUAN_RILIS.md.
  static const bool isTestBuild = bool.fromEnvironment('VERSI_UJI');

  static const double cardBorderRadius = 10.0;
  static const double buttonBorderRadius = 10.0;
  static const double chipBorderRadius = 8.0;
  static const double badgeBorderRadius = 6.0;
  static const double buttonHeight = 52.0;
  static const double inputBorderRadius = 10.0;
  static const double borderWidth = 1.6;
  static const double strongBorderWidth = 2.0;
}
