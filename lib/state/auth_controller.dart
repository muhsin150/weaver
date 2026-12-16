// ============================================================================
// KİMLİK DOĞRULAMA KONTROLCÜSÜ (AuthController)
// ----------------------------------------------------------------------------
// Kullanıcının oturum durumunu ve Firestore profil bilgilerini yönetir.
// Giriş/çıkış yapıldığında `PlanController.attachUser(uid)` çağırarak
// kullanıcının planlarının bulutla senkron kalmasını sağlar.
//
// `enabled: false` parametresi, Firebase başlatılmadan çalışan arayüz
// testlerinin misafir modda sorunsuz geçmesini sağlar.
// ============================================================================

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/user_repository.dart';
import 'plan_controller.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    AuthService? authService,
    UserRepository? repository,
    PlanController? planController,
    bool enabled = true,
  })  : _enabled = enabled,
        _auth = enabled ? (authService ?? AuthService()) : null,
        _repo = enabled ? (repository ?? UserRepository()) : null,
        _planController = planController;

  final bool _enabled;
  final AuthService? _auth;
  final UserRepository? _repo;
  PlanController? _planController;

  StreamSubscription<User?>? _sub;
  UserProfile? _profile;
  bool _isBusy = false;
  bool _firebaseReady = false;
  String? _error;

  UserProfile? get profile => _profile;
  bool get isSignedIn => _profile != null;
  bool get isBusy => _isBusy;
  bool get firebaseReady => _firebaseReady;
  String? get error => _error;

  void bindPlanController(PlanController controller) {
    _planController = controller;
  }

  /// Uygulama başlarken Firebase Auth oturum dinleyicisini başlatır.
  Future<void> init({bool ready = true}) async {
    _firebaseReady = ready && _enabled;
    if (!_firebaseReady || _auth == null) {
      notifyListeners();
      return;
    }

    final current = _auth.currentUser;
    if (current != null) {
      await _syncSignedInUser(_auth.profileFromUser(current));
    }

    _sub?.cancel();
    _sub = _auth.authStateChanges.listen((user) async {
      if (user == null) {
        if (_profile != null) {
          _profile = null;
          notifyListeners();
          await _planController?.attachUser(null);
        }
        return;
      }
      if (_profile?.uid != user.uid) {
        await _syncSignedInUser(_auth.profileFromUser(user));
      }
    });
    notifyListeners();
  }

  /// E-posta ve şifre ile yeni hesap açar, profili Firestore'a kaydeder.
  Future<bool> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    return _runAuth(() async {
      final profile = await _auth!.signUpWithEmail(
        name: name,
        email: email,
        password: password,
      );
      await _syncSignedInUser(profile);
    });
  }

  /// E-posta ve şifre ile giriş yapar.
  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _runAuth(() async {
      final profile = await _auth!.signInWithEmail(
        email: email,
        password: password,
      );
      await _syncSignedInUser(profile);
    });
  }

  /// Google hesabı ile giriş yapar.
  Future<bool> signInWithGoogle() async {
    return _runAuth(() async {
      final profile = await _auth!.signInWithGoogle();
      await _syncSignedInUser(profile);
    });
  }

  /// Şifre sıfırlama e-postası gönderir.
  Future<bool> sendPasswordReset(String email) async {
    return _runAuth(() async {
      await _auth!.sendPasswordReset(email);
    });
  }

  /// Görünen adı hem Firebase Auth hem Firestore'da günceller.
  Future<bool> updateDisplayName(String newName) async {
    final current = _profile;
    if (current == null || !_firebaseReady || _auth == null) return false;
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      _error = 'İsim boş bırakılamaz.';
      notifyListeners();
      return false;
    }

    return _runAuth(() async {
      await _auth.updateDisplayName(trimmed);
      await _repo?.updateDisplayName(current.uid, trimmed);
      _profile = current.copyWith(
        displayName: trimmed,
        updatedAt: DateTime.now(),
      );
    });
  }

  /// Oturumu kapatır.
  Future<void> signOut() async {
    if (!_firebaseReady || _auth == null) return;
    _setBusy(true);
    try {
      await _auth.signOut();
      _profile = null;
      _error = null;
      notifyListeners();
      await _planController?.attachUser(null);
    } finally {
      _setBusy(false);
    }
  }

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  Future<bool> _runAuth(Future<void> Function() action) async {
    if (!_firebaseReady || _auth == null) {
      _error = 'Firebase bağlantısı şu an hazır değil.';
      notifyListeners();
      return false;
    }
    _error = null;
    _setBusy(true);
    try {
      await action();
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Beklenmeyen bir sorun oluştu. Lütfen tekrar dene.';
      notifyListeners();
      return false;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _syncSignedInUser(UserProfile initial) async {
    var synced = initial;
    if (_repo != null) {
      try {
        synced = await _repo.upsertUserProfile(initial);
      } catch (_) {
        // Ağ geçici olarak yoksa bile Auth oturumu açık kalsın.
      }
    }
    _profile = synced;
    notifyListeners();
    await _planController?.attachUser(synced.uid);
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
