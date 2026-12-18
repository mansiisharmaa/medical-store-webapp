import 'package:shared_preferences/shared_preferences.dart';

import 'backend.dart';

/// Keeps this device's own settings (only the theme) on the device.
class PrefsLocalSettings implements LocalSettings {
  static const String _key = 'medistore_dark_mode';

  @override
  Future<bool> readDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  @override
  Future<void> writeDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
