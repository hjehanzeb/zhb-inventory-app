class AppConfig {
  // Override at build time with:
  // flutter run --dart-define=API_BASE_URL=... --dart-define=WS_URL=... --dart-define=DEVICE_TOKEN=...
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static const wsUrl = String.fromEnvironment(
    'WS_URL',
    defaultValue: 'ws://10.0.2.2:8000/ws',
  );

  // Shared device token. Seeded from dart-define; the settings screen can
  // replace it at runtime (stored in secure storage).
  static const seedDeviceToken = String.fromEnvironment(
    'DEVICE_TOKEN',
    defaultValue: 'zhb-shared-device-token',
  );

  static const pollInterval = Duration(seconds: 10);
}
