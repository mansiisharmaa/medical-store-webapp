import 'package:flutter/services.dart' show rootBundle;

import 'data/prefs_persistence.dart';
import 'data/store.dart';

/// The one store the whole app reads from and writes to.
final Store store = Store(
  persistence: PrefsPersistence(),
  loadSeed: () => rootBundle.loadString('assets/data/seed.json'),
);
