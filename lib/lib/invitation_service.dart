import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InvitationService {
  final FirebaseFunctions functions = FirebaseFunctions.instance;

  String generateCode(String uid) {
    return 'LAV-${uid.substring(0, 6).toUpperCase()}';
  }

  /// Uses a trusted callable function because Firestore does not expose
  /// another user's private profile or invitation record to clients.
  Future<void> validateInvitationCode(String code) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) return;

    final result = await functions
        .httpsCallable('validateInvitationCode')
        .call(<String, dynamic>{'code': normalizedCode});
    if (result.data is! Map || result.data['valid'] != true) {
      throw Exception('رمز الدعوة غير صحيح');
    }
  }

  Future<void> createInvitationCode(String uid) async {
    // The invitation code is created atomically with the user's profile
    // during registration; clients cannot edit invitation counters.
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw Exception('لا يمكن إنشاء رمز لحساب آخر');
    }
  }

  Future<void> applyInvitationCode(String code) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) return;
    if (FirebaseAuth.instance.currentUser == null) {
      throw Exception('يجب تسجيل الدخول أولاً');
    }

    await functions
        .httpsCallable('applyInvitationCode')
        .call(<String, dynamic>{'code': normalizedCode});
  }
}
