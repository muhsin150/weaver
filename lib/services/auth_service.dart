// ============================================================================
// KİMLİK DOĞRULAMA SERVİSİ (Firebase Auth + Google Sign-In)
// ----------------------------------------------------------------------------
// E-posta/Şifre ile kayıt ve giriş, Google ile giriş, şifre sıfırlama ve
// çıkış işlemlerini yönetir.
//
// Önemli Web / Mobil ayrımı (`google_sign_in` 7.x):
//   - Web'de `GoogleSignIn.instance.initialize()` çağrılmaz; bunun yerine
//     doğrudan `FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider())`
//     kullanılır. Aksi hâlde Web Client ID olmayan ortamlarda donma yaşanabilir.
//   - Çıkış yaparken de Web'de `GoogleSignIn.instance.signOut()` çağrılmaz.
// ============================================================================

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_profile.dart';

/// Kullanıcıya doğrudan gösterilebilecek anlaşılır Türkçe hata.
class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  /// Firebase projesi (`chentic`) için Web OAuth İstemci Kimliği;
  /// `google_sign_in` 7.x Android tarafında `idToken` alabilmek için gereklidir.
  static const String _googleServerClientId =
      '232268100352-bi5tt0d9gsgli44gm3s3e5ngk9r4leg9.apps.googleusercontent.com';

  final FirebaseAuth _auth;
  Future<void>? _googleInit;

  Future<void> _ensureGoogleInitialized() => _googleInit ??=
      GoogleSignIn.instance.initialize(serverClientId: _googleServerClientId);

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Firebase Auth kullanıcısını Weaver'ın `UserProfile` nesnesine çevirir.
  UserProfile profileFromUser(User user, {String? overrideName}) {
    final now = DateTime.now();
    final providerId = user.providerData.isNotEmpty
        ? user.providerData.first.providerId
        : '';
    final provider = switch (providerId) {
      'google.com' => 'google',
      'password' => 'password',
      _ => user.isAnonymous ? 'anonymous' : 'password',
    };

    return UserProfile(
      uid: user.uid,
      displayName: overrideName ?? user.displayName ?? '',
      email: user.email ?? '',
      photoUrl: user.photoURL ?? '',
      provider: provider,
      createdAt: user.metadata.creationTime ?? now,
      updatedAt: now,
    );
  }

  /// E-posta ve şifre ile yeni hesap oluşturur.
  Future<UserProfile> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Hesap oluşturulamadı. Lütfen tekrar dene.');
      }
      final trimmedName = name.trim();
      if (trimmedName.isNotEmpty) {
        await user.updateDisplayName(trimmedName);
        await user.reload();
      }
      return profileFromUser(
        _auth.currentUser ?? user,
        overrideName: trimmedName,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapError(e));
    }
  }

  /// E-posta ve şifre ile giriş yapar.
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Giriş yapılamadı. Lütfen tekrar dene.');
      }
      return profileFromUser(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapError(e));
    }
  }

  /// Google hesabı ile giriş yapar (Web'de popup, mobilde GoogleSignIn 7.x).
  Future<UserProfile> signInWithGoogle() async {
    try {
      UserCredential cred;
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..setCustomParameters({'prompt': 'select_account'});
        try {
          cred = await _auth.signInWithPopup(provider);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'popup-blocked') {
            await _auth.signInWithRedirect(provider);
            throw const AuthException('Google girişine yönlendiriliyorsun...');
          }
          rethrow;
        }
      } else {
        await _ensureGoogleInitialized();
        final googleUser = await GoogleSignIn.instance.authenticate();
        final googleAuth = googleUser.authentication;
        final idToken = googleAuth.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw const AuthException(
            'Google kimlik belirteci alınamadı. Firebase SHA-1 ayarını kontrol et.',
          );
        }
        final credential = GoogleAuthProvider.credential(
          idToken: idToken,
        );
        cred = await _auth.signInWithCredential(credential);
      }
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Google ile giriş tamamlanamadı.');
      }
      return profileFromUser(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapError(e));
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthException('Google girişi iptal edildi.');
      }
      throw AuthException('Google ile giriş yapılamadı (${e.code.name}).');
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('Google ile giriş sırasında bir sorun oluştu.');
    }
  }

  /// Şifre sıfırlama bağlantısı gönderir.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapError(e));
    }
  }

  /// Kullanıcının görünen adını Firebase Auth tarafında günceller.
  Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.updateDisplayName(name.trim());
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapError(e));
    }
  }

  /// Oturumu kapatır.
  Future<void> signOut() async {
    try {
      if (!kIsWeb) {
        await _ensureGoogleInitialized();
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {
      // Mobil Google oturumu zaten kapalıysa yoksay.
    }
    await _auth.signOut();
  }

  String _mapError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Bu e-posta adresiyle zaten bir hesap var.';
      case 'invalid-email':
        return 'Geçerli bir e-posta adresi gir.';
      case 'weak-password':
        return 'Şifre en az 6 karakter olmalı.';
      case 'user-not-found':
        return 'Bu e-posta ile kayıtlı bir hesap bulunamadı.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-posta veya şifre hatalı.';
      case 'user-disabled':
        return 'Bu hesap devre dışı bırakılmış.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Google giriş penceresi kapatıldı.';
      case 'popup-blocked':
        return 'Tarayıcı açılır pencereyi engelledi. İzin verip tekrar dene.';
      case 'unauthorized-domain':
        return 'Bu alan adı Google girişi için yetkilendirilmemiş.';
      case 'operation-not-allowed':
        return 'Bu giriş yöntemi henüz Firebase üzerinde etkin değil.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.';
      case 'network-request-failed':
        return 'İnternet bağlantısı kurulamadı.';
      default:
        return 'Kimlik doğrulama başarısız (${e.code}).';
    }
  }
}
