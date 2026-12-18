import 'package:flutter/services.dart' show rootBundle;

import 'data/firestore_backend.dart';
import 'data/local_settings.dart';
import 'data/store.dart';

/// The one store the whole app reads from and writes to. Created in `main`
/// once Firebase is ready.
late final Store store;

void createStore() {
  store = Store(
    backend: FirestoreBackend(),
    local: PrefsLocalSettings(),
    loadSeed: () => rootBundle.loadString('assets/data/seed.json'),
  );
}
