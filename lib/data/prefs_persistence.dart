import 'package:shared_preferences/shared_preferences.dart';

import 'store.dart';

/// Keeps the state in the browser's local storage, so each visitor has their
/// own copy of the data and nothing is sent to a server.
class PrefsPersistence implements Persistence {
  static const String _key = 'medistore_state_v1';

  @override
  Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  @override
  Future<void> write(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value);
  }
}
