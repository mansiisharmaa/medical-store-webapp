// Where the store's data lives. The app talks to Firestore through this
// interface; the tests use the in-memory version.

enum ChangeKind { set, update, delete }

/// One write to one document.
class Change {
  const Change.set(this.collection, this.id, this.data)
      : kind = ChangeKind.set,
        increments = const {};

  /// Changes only the given fields. [increments] are added to the stored
  /// numbers, so two devices selling at once do not overwrite each other.
  const Change.update(
    this.collection,
    this.id,
    this.data, {
    this.increments = const {},
  }) : kind = ChangeKind.update;

  const Change.delete(this.collection, this.id)
      : kind = ChangeKind.delete,
        data = const {},
        increments = const {};

  final ChangeKind kind;
  final String collection;
  final String id;
  final Map<String, dynamic> data;
  final Map<String, num> increments;
}

/// A failure the backend can explain to the user.
class BackendException implements Exception {
  BackendException(this.message);
  final String message;

  @override
  String toString() => message;
}

typedef DocsCallback = void Function(List<Map<String, dynamic>> docs);

abstract class Backend {
  /// Email of the signed-in staff member, or null when only viewing.
  String? get userEmail;

  /// True when the signed-in account may change the data.
  bool get canWrite;

  /// Called whenever [userEmail] or [canWrite] changes.
  void Function()? onAuthChanged;

  /// Calls [onData] with every document of [collection], now and after each
  /// change. Each document carries its id as `_id`.
  void watch(
    String collection,
    DocsCallback onData,
    void Function(Object error) onError,
  );

  /// Applies all the changes, or none of them.
  Future<void> commit(List<Change> changes);

  Future<void> signIn(String email, String password);

  Future<void> signOut();
}

/// Settings that belong to one device rather than to the shared store.
abstract class LocalSettings {
  Future<bool> readDarkMode();
  Future<void> writeDarkMode(bool value);
}

class MemoryLocalSettings implements LocalSettings {
  bool dark = false;

  @override
  Future<bool> readDarkMode() async => dark;

  @override
  Future<void> writeDarkMode(bool value) async {
    dark = value;
  }
}

/// Keeps everything in memory. Used by the tests.
class MemoryBackend implements Backend {
  MemoryBackend({this.canWrite = true});

  final Map<String, Map<String, Map<String, dynamic>>> _data = {};
  final Map<String, List<DocsCallback>> _watchers = {};

  @override
  bool canWrite;

  @override
  String? get userEmail => canWrite ? 'staff@example.com' : null;

  @override
  void Function()? onAuthChanged;

  List<Map<String, dynamic>> _docs(String collection) {
    final docs = _data[collection] ?? const {};
    return [
      for (final e in docs.entries) {...e.value, '_id': e.key},
    ];
  }

  @override
  void watch(
    String collection,
    DocsCallback onData,
    void Function(Object error) onError,
  ) {
    _watchers.putIfAbsent(collection, () => []).add(onData);
    onData(_docs(collection));
  }

  @override
  Future<void> commit(List<Change> changes) async {
    if (!canWrite) throw BackendException('Sign in to make changes.');
    final touched = <String>{};
    for (final c in changes) {
      final docs = _data.putIfAbsent(c.collection, () => {});
      touched.add(c.collection);
      switch (c.kind) {
        case ChangeKind.set:
          docs[c.id] = Map<String, dynamic>.from(c.data);
        case ChangeKind.delete:
          docs.remove(c.id);
        case ChangeKind.update:
          final doc = docs[c.id];
          if (doc == null) {
            throw BackendException('That record no longer exists.');
          }
          doc.addAll(c.data);
          for (final e in c.increments.entries) {
            doc[e.key] = ((doc[e.key] as num?) ?? 0) + e.value;
          }
      }
    }
    for (final collection in touched) {
      for (final w in _watchers[collection] ?? const <DocsCallback>[]) {
        w(_docs(collection));
      }
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    canWrite = true;
    onAuthChanged?.call();
  }

  @override
  Future<void> signOut() async {
    canWrite = false;
    onAuthChanged?.call();
  }
}
