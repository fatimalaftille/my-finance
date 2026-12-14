import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class FirebaseServices {
  FirebaseServices._();

  static FirebaseAuth get auth => FirebaseAuth.instance;
  static FirebaseFirestore get firestore => FirebaseFirestore.instance;
}

abstract interface class AuthService {
  Stream<User?> get authStateChanges;

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signIn({required String email, required String password});

  Future<void> signInWithGoogle();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> signOut();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseServices.auth,
      _firestore = firestore ?? FirebaseServices.firestore;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await result.user?.updateDisplayName(name);
    await _writeProfile(result.user, name: name);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _writeProfile(result.user);
  }

  @override
  Future<void> signInWithGoogle() async {
    if (!kIsWeb) {
      throw UnsupportedError('Google sign-in is currently configured for Web.');
    }
    final result = await _auth.signInWithPopup(GoogleAuthProvider());
    await _writeProfile(result.user);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> signOut() => _auth.signOut();

  Future<void> _writeProfile(User? user, {String? name}) async {
    if (user == null) return;

    final profile = <String, Object?>{
      'uid': user.uid,
      'email': user.email,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final profileName = name ?? user.displayName;
    if (profileName != null && profileName.isNotEmpty) {
      profile['name'] = profileName;
    }
    if (user.photoURL != null) {
      profile['photoUrl'] = user.photoURL;
    }

    await _firestore
        .collection('users')
        .doc(user.uid)
        .set(profile, SetOptions(merge: true));
  }
}
