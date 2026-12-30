import 'package:firebase_auth/firebase_auth.dart';

/// Manages Firebase Authentication operations.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  // User informations

  /// Returns the currently authenticated user.
  User? get currentUser => _auth.currentUser;

  /// Returns the currently authenticated user's ID.
  String? get userId => currentUser?.uid;

  /// Returns the current user's email address.
  String? get email => currentUser?.email;

  /// Returns the current user's display name.
  String? get displayName => currentUser?.displayName;

  /// Returns the current user's profile photo URL.
  String? get photoURL => currentUser?.photoURL;

  /// Returns whether a user is currently authenticated.
  bool get isAuthenticated => currentUser != null;

  /// Returns whether the current user's email is verified.
  bool get isEmailVerified => currentUser?.emailVerified ?? false;

  /// Authentication state stream.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Signup and login

  /// Creates a new account using email and password.
  Future<UserCredential> signup({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    await credential.user!.updateDisplayName(displayName);

    return credential;
  }

  /// Signs in an existing user.
  Future<UserCredential> login({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Signs out the current user.
  Future<void> logout() {
    return _auth.signOut();
  }

  // Profile management

  /// Updates the user's display name.
  Future<void> updateDisplayName(String name) async {
    final user = _requireUser();

    await user.updateDisplayName(name);
    await user.reload();
  }

  /// Updates the user's profile photo URL.
  Future<void> updatePhotoURL(String? url) async {
    final user = _requireUser();

    await user.updatePhotoURL(url);
    await user.reload();
  }

  /// Updates both the display name and profile photo.
  Future<void> updateProfile({String? displayName, String? photoURL}) async {
    final user = _requireUser();

    if (displayName != null) {
      await user.updateDisplayName(displayName);
    }

    await user.updatePhotoURL(photoURL);
    await user.reload();
  }

  // Email management

  /// Sends an email verification message.
  Future<void> sendEmailVerification() async {
    final user = _requireUser();

    await user.sendEmailVerification();
  }

  /// Reloads the current user and retrieves updated information.
  Future<User?> reloadCurrentUser() async {
    final user = currentUser;

    if (user == null) return null;

    await user.reload();

    return currentUser;
  }

  /// Sends a verification link to change the user's email address.
  Future<void> updateEmail(String newEmail) async {
    final user = _requireUser();

    await user.verifyBeforeUpdateEmail(newEmail);
  }

  // Password management

  /// Sends a password reset email.
  Future<void> resetPassword(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  /// Changes the user's password after reauthentication.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _requireUser();
    final userEmail = user.email;

    if (userEmail == null) {
      throw FirebaseAuthException(
        code: 'missing-email',
        message: 'The current account has no email address.',
      );
    }

    final credential = EmailAuthProvider.credential(
      email: userEmail,
      password: currentPassword,
    );

    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  // Account management

  /// Reauthenticates the current user using email and password.
  Future<void> reauthenticate({
    required String email,
    required String password,
  }) async {
    final user = _requireUser();

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );

    await user.reauthenticateWithCredential(credential);
  }

  /// Permanently deletes the current account after reauthentication.
  Future<void> deleteAccount({
    required String email,
    required String password,
  }) async {
    final user = _requireUser();

    await reauthenticate(email: email, password: password);

    await user.delete();
  }

  // Internal helpers

  /// Returns the current user or throws an exception if nobody is signed in.
  User _requireUser() {
    final user = currentUser;

    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No authenticated user was found.',
      );
    }

    return user;
  }
}
