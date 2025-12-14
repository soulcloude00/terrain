import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get userChanges => _auth.userChanges();

  Future<User?> signIn(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential.user;
    } on FirebaseAuthException catch (e) {
      debugPrint("Auth Error: ${e.code}");
      rethrow;
    }
  }

  Future<User?> signUp(String email, String password, String username) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        await credential.user!.updateDisplayName(username);
        await credential.user!
            .reload(); // Refresh to ensure displayName is available
      }

      return _auth.currentUser;
    } on FirebaseAuthException catch (e) {
      debugPrint("Auth Error: ${e.code}");
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
