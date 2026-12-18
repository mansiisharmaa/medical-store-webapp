import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'backend.dart';

/// The shared store in Cloud Firestore. The web app and the Android app both
/// use it, so they always show the same data.
///
/// Anyone can read. Only accounts listed in `medistore_staff` can write; the
/// Firestore security rules enforce that, this class only mirrors it.
class FirestoreBackend implements Backend {
  FirestoreBackend() {
    _auth.authStateChanges().listen(_onUser);
  }

  static const String _prefix = 'medistore_';

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _email;
  bool _staff = false;

  @override
  String? get userEmail => _staff ? _email : null;

  @override
  bool get canWrite => _staff;

  @override
  void Function()? onAuthChanged;

  Future<bool> _isStaff(User user) async {
    try {
      final doc = await _db.collection('${_prefix}staff').doc(user.uid).get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  Future<void> _onUser(User? user) async {
    final staff = user == null ? false : await _isStaff(user);
    _email = user?.email;
    _staff = staff;
    onAuthChanged?.call();
  }

  @override
  void watch(
    String collection,
    DocsCallback onData,
    void Function(Object error) onError,
  ) {
    _db.collection('$_prefix$collection').snapshots().listen(
      (snapshot) {
        onData([
          for (final d in snapshot.docs) {...d.data(), '_id': d.id},
        ]);
      },
      onError: (Object e) => onError(e),
    );
  }

  @override
  Future<void> commit(List<Change> changes) async {
    // A Firestore batch holds at most 500 writes.
    const size = 400;
    try {
      for (var start = 0; start < changes.length; start += size) {
        final end =
            start + size > changes.length ? changes.length : start + size;
        final batch = _db.batch();
        for (final c in changes.sublist(start, end)) {
          final ref = _db.collection('$_prefix${c.collection}').doc(c.id);
          switch (c.kind) {
            case ChangeKind.set:
              batch.set(ref, c.data);
            case ChangeKind.delete:
              batch.delete(ref);
            case ChangeKind.update:
              batch.update(ref, <String, Object?>{
                ...c.data,
                for (final e in c.increments.entries)
                  e.key: FieldValue.increment(e.value),
              });
          }
        }
        await batch.commit();
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw BackendException('Sign in with a staff account to make changes.');
      }
      throw BackendException('The change could not be saved (${e.code}).');
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    final UserCredential credential;
    try {
      credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'network-request-failed':
          throw BackendException('No connection. Try again when you are online.');
        case 'too-many-requests':
          throw BackendException('Too many attempts. Wait a minute and try again.');
        default:
          throw BackendException('Wrong email or password.');
      }
    }
    final user = credential.user;
    if (user == null || !await _isStaff(user)) {
      await _auth.signOut();
      throw BackendException('This account is not on the Medical Store staff list.');
    }
    _email = user.email;
    _staff = true;
    onAuthChanged?.call();
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _email = null;
    _staff = false;
    onAuthChanged?.call();
  }
}
