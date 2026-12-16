// ============================================================================
// KULLANICI PROFİL MODELİ
// ----------------------------------------------------------------------------
// Cloud Firestore `users/{uid}` koleksiyonundaki kullanıcı belgesini ve
// Firebase Auth oturum bilgilerini temsil eder.
// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String photoUrl;

  /// Giriş yöntemi: 'password', 'google', 'anonymous'
  final String provider;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.photoUrl,
    required this.provider,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Ekranda gösterilecek isim: ad yoksa e-postanın başını, o da yoksa "Gezgin"
  String get effectiveName {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (email.contains('@')) return email.split('@').first;
    return 'Misafir';
  }

  /// Profil dairesinde gösterilecek baş harf(ler).
  String get initials {
    final name = effectiveName.trim();
    if (name.isEmpty) return 'W';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  String get providerLabel => switch (provider) {
        'google' => 'Google Hesabı',
        'password' => 'E-posta & Şifre',
        'anonymous' => 'Misafir Oturum',
        _ => 'Hesap',
      };

  UserProfile copyWith({
    String? displayName,
    String? email,
    String? photoUrl,
    String? provider,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      provider: provider ?? this.provider,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// İlk oluşturma sırasında Firestore'a yazılacak alanlar.
  /// Güvenlik kuralları (`firestore.rules`) bu anahtarları ve uzunlukları doğrular.
  Map<String, dynamic> toFirestoreCreate() => {
        'uid': uid,
        'displayName': _clamp(displayName, 80),
        'email': _clamp(email, 160),
        'photoUrl': _clamp(photoUrl, 500),
        'provider': _safeProvider(provider),
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      };

  /// Güncelleme sırasında Firestore'a yazılacak alanlar (`uid` ve `createdAt`
  /// değiştirilmeden korunur).
  Map<String, dynamic> toFirestoreUpdate() => {
        'uid': uid,
        'displayName': _clamp(displayName, 80),
        'email': _clamp(email, 160),
        'photoUrl': _clamp(photoUrl, 500),
        'provider': _safeProvider(provider),
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      };

  factory UserProfile.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return UserProfile(
      uid: (data['uid'] as String?) ?? doc.id,
      displayName: (data['displayName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      photoUrl: (data['photoUrl'] as String?) ?? '',
      provider: (data['provider'] as String?) ?? 'password',
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  static DateTime _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  static String _clamp(String s, int max) =>
      s.length <= max ? s : s.substring(0, max);

  static String _safeProvider(String p) =>
      (p == 'google' || p == 'password' || p == 'anonymous') ? p : 'password';
}
