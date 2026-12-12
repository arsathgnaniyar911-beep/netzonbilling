import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../firebase_options.dart';

const String authorizedEmail = 'netzonefabrics@gmail.com';
const String unauthorizedAccessMessage =
    'Access denied. This account is not authorized to access Netzone Invoice Manager.';

class UnauthorizedAccountException implements Exception {
  final String message;
  const UnauthorizedAccountException([this.message = unauthorizedAccessMessage]);

  @override
  String toString() => message;
}

class AuthCanceledException implements Exception {
  const AuthCanceledException();

  @override
  String toString() => 'Sign-in was canceled.';
}

class AuthService {
  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;

  AuthService({
    FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(
              scopes: const ['email', 'profile'],
              serverClientId: DefaultFirebaseOptions.webOAuthClientId,
            );

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  static bool isAuthorizedUser(User? user) {
    if (user == null || !user.emailVerified) return false;
    final email = (user.email ?? '').trim().toLowerCase();
    return email == authorizedEmail;
  }

  Future<User?> signInWithGoogle() async {
    // Ensure Google account picker opens so the owner can choose netzonefabrics@gmail.com
    try {
      await _googleSignIn.signOut();
    } catch (_) {}

    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      throw const AuthCanceledException();
    }

    final googleAuth = await googleUser.authentication;
    if (googleAuth.idToken == null && googleAuth.accessToken == null) {
      throw FirebaseAuthException(
        code: 'missing-google-token',
        message:
            'Google Sign-In did not return an ID token. Verify Android SHA-1 and google-services.json in Firebase Console.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await _auth.signInWithCredential(credential);
    final signedInUser = userCredential.user;

    if (!isAuthorizedUser(signedInUser)) {
      await signOutUser();
      throw const UnauthorizedAccountException(unauthorizedAccessMessage);
    }

    return signedInUser;
  }

  Future<void> signOutUser() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  static bool isExpiredSessionError(Object err) {
    if (err is FirebaseAuthException) {
      return err.code == 'user-token-expired' ||
          err.code == 'requires-recent-login' ||
          err.code == 'invalid-user-token';
    }
    final msg = err.toString().toLowerCase();
    return msg.contains('permission-denied') ||
        msg.contains('unauthenticated') ||
        msg.contains('token-expired');
  }

  static bool isNetworkFirebaseError(Object err) {
    if (err is FirebaseException) {
      return err.code == 'network-request-failed' || err.code == 'unavailable';
    }
    final msg = err.toString().toLowerCase();
    return msg.contains('network') ||
        msg.contains('socketexception') ||
        msg.contains('unavailable') ||
        msg.contains('offline');
  }

  static String formatFirebaseAuthError(Object err) {
    if (err is UnauthorizedAccountException) return err.message;
    if (err is AuthCanceledException) return '';
    if (err is FirebaseAuthException) {
      switch (err.code) {
        case 'network-request-failed':
          return 'Network error while contacting Google/Firebase. Please check your internet connection and try again.';
        case 'user-disabled':
          return 'This Google account has been disabled in Firebase Authentication.';
        case 'account-exists-with-different-credential':
          return 'An account already exists with a different sign-in method.';
        case 'missing-google-token':
          return err.message ?? 'Missing Google ID token.';
        default:
          return err.message?.isNotEmpty == true
              ? err.message!
              : 'Google Sign-In failed (${err.code}). Please try again.';
      }
    }
    final text = err.toString();
    if (text.contains('ApiException: 10')) {
      return 'Google Sign-In configuration error (Code 10). Add your Android SHA-1 fingerprint to Firebase Console and place google-services.json in android/app/.';
    }
    if (text.contains('ApiException: 7') || text.contains('network_error')) {
      return 'Network error during Google Sign-In. Check internet access and try again.';
    }
    return text.replaceFirst('Exception: ', '');
  }
}
