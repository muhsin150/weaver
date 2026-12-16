// ============================================================================
// KULLANICI & PLAN VERİTABANI SERVİSİ (Cloud Firestore)
// ----------------------------------------------------------------------------
// Giriş yapan kullanıcının profilini (`users/{uid}`) ve güncel planını
// (`users/{uid}/plans/current`) Cloud Firestore'da saklar ve okur.
// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/plan.dart';
import '../models/user_profile.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _planDoc(String uid) =>
      _userDoc(uid).collection('plans').doc('current');

  /// Kullanıcı profilini oluşturur veya günceller.
  /// Mevcut belgedeki `createdAt` alanını korur (`firestore.rules` gereği
  /// güncellemede değişmez kalmalıdır).
  Future<UserProfile> upsertUserProfile(UserProfile profile) async {
    final ref = _userDoc(profile.uid);
    final snap = await ref.get();
    final now = DateTime.now();

    if (!snap.exists) {
      final created = UserProfile(
        uid: profile.uid,
        displayName: profile.displayName,
        email: profile.email,
        photoUrl: profile.photoUrl,
        provider: profile.provider,
        createdAt: profile.createdAt,
        updatedAt: now,
      );
      await ref.set(created.toFirestoreCreate());
      return created;
    }

    final existingData = snap.data() ?? const <String, dynamic>{};
    final existingCreatedAt = existingData['createdAt'];
    final existingName = (existingData['displayName'] as String?) ?? '';

    final mergedName = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()
        : existingName;

    final updated = UserProfile(
      uid: profile.uid,
      displayName: mergedName,
      email: profile.email.isNotEmpty
          ? profile.email
          : (existingData['email'] as String? ?? ''),
      photoUrl: profile.photoUrl.isNotEmpty
          ? profile.photoUrl
          : (existingData['photoUrl'] as String? ?? ''),
      provider: profile.provider,
      createdAt: existingCreatedAt is Timestamp
          ? existingCreatedAt.toDate()
          : profile.createdAt,
      updatedAt: now,
    );

    final payload = updated.toFirestoreUpdate();
    if (existingCreatedAt is Timestamp) {
      // Sunucudaki orijinal Timestamp'i birebir koru.
      payload['createdAt'] = existingCreatedAt;
    }
    await ref.update(payload);
    return updated;
  }

  /// Kullanıcının Firestore'daki profilini getirir.
  Future<UserProfile?> fetchUserProfile(String uid) async {
    final snap = await _userDoc(uid).get();
    if (!snap.exists) return null;
    return UserProfile.fromFirestore(snap);
  }

  /// Kullanıcının görünen adını günceller.
  Future<void> updateDisplayName(String uid, String displayName) async {
    final clamped = displayName.trim();
    final safeName = clamped.length <= 80 ? clamped : clamped.substring(0, 80);
    await _userDoc(uid).update({
      'displayName': safeName,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Map<String, dynamic> _planPayload(Plan plan) {
    final json = plan.toJson();
    final originalInput = (json['originalInput'] as String?) ?? '';
    final summary = (json['summary'] as String?) ?? '';
    final tasks = (json['tasks'] as List?) ?? const [];

    return {
      'startDate': _clamp(json['startDate'] as String, 64),
      'endDate': _clamp(json['endDate'] as String, 64),
      'originalInput': _clamp(originalInput, 4000),
      'summary': _clamp(summary, 1000),
      'tasks': tasks.length <= 200 ? tasks : tasks.sublist(0, 200),
      'updatedAt': Timestamp.fromDate(plan.updatedAt ?? DateTime.now()),
    };
  }

  /// Kullanıcının aktif planını Cloud Firestore'a (`users/{uid}/plans/current`)
  /// ve geçmiş kaydını (`users/{uid}/plans/{planId}`) yazar.
  Future<void> savePlan(String uid, Plan plan) async {
    final payload = _planPayload(plan);
    await _planDoc(uid).set(payload);
    if (plan.id.isNotEmpty && plan.id != 'current') {
      await _userDoc(uid).collection('plans').doc(plan.id).set(payload);
    }
  }

  /// Kullanıcının Cloud Firestore'daki aktif planını okur.
  Future<Plan?> loadPlan(String uid) async {
    try {
      final snap = await _planDoc(uid).get();
      if (!snap.exists) return null;
      final data = snap.data();
      if (data == null) return null;
      final ts = data['updatedAt'];
      return Plan.fromJson(
        data,
        updatedAtOverride: ts is Timestamp ? ts.toDate() : null,
      );
    } catch (_) {
      return null;
    }
  }

  /// Kullanıcının Cloud Firestore'daki geçmiş planlarını (en yeni başta) okur.
  Future<List<Plan>> loadRecentPlans(String uid, {int limit = 6}) async {
    try {
      final query = await _userDoc(uid)
          .collection('plans')
          .orderBy('updatedAt', descending: true)
          .limit(limit + 1)
          .get();

      final list = <Plan>[];
      for (final doc in query.docs) {
        if (doc.id == 'current') continue;
        final data = doc.data();
        final ts = data['updatedAt'];
        list.add(
          Plan.fromJson(
            data,
            idOverride: doc.id,
            updatedAtOverride: ts is Timestamp ? ts.toDate() : null,
          ),
        );
        if (list.length >= limit) break;
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  /// Kullanıcının Cloud Firestore'daki aktif plan işaretçisini siler.
  Future<void> clearPlan(String uid) async {
    await _planDoc(uid).delete();
  }

  /// Belirli bir geçmiş planı Cloud Firestore'dan siler.
  Future<void> deleteRecentPlan(String uid, String planId) async {
    if (planId.isEmpty || planId == 'current') return;
    await _userDoc(uid).collection('plans').doc(planId).delete();
  }

  static String _clamp(String s, int max) =>
      s.length <= max ? s : s.substring(0, max);
}
