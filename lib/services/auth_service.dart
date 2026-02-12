import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  AuthService(this._auth);

  final FirebaseAuth _auth;

  /// Exposes Firebase auth state for app-level gatekeeping.
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Ensures we always have an anonymous user for Firestore scoping.
  Future<User> signInAnonymouslyIfNeeded() async {
    final existing = _auth.currentUser;
    if (existing != null) {
      return existing;
    }

    final result = await _auth.signInAnonymously();
    final user = result.user;
    if (user == null) {
      throw StateError('Anonymous sign-in did not return a user.');
    }

    return user;
  }
}
