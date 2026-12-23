

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InvitationService {
  final FirebaseFirestore db = FirebaseFirestore.instance;

  String generateCode(String uid) {
    return 'LAV-${uid.substring(0, 6).toUpperCase()}';
  }

  Future<void> createInvitationCode(String uid) async {
    final userRef = db.collection('users').doc(uid);
    final user = await userRef.get();

    if (!user.exists) return;

    if (user.data()?['inviteCode'] != null) return;

    final code = generateCode(uid);

    await userRef.update({
      'inviteCode': code,
      'invitedCount': 0,
      'invitationRewards': 0,
    });
  }

  Future<void> applyInvitationCode(String code) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      throw Exception('يجب تسجيل الدخول أولاً');
    }

    final myRef = db.collection('users').doc(currentUser.uid);
    final myUser = await myRef.get();

    if (!myUser.exists) {
      throw Exception('الحساب غير موجود');
    }

    if (myUser.data()?['invitedBy'] != null) {
      throw Exception('تم استخدام رمز دعوة مسبقاً');
    }

    final query = await db.collection('users')
        .where('inviteCode', isEqualTo: code.trim().toUpperCase())
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      throw Exception('رمز الدعوة غير صحيح');
    }

    final inviter = query.docs.first;

    if (inviter.id == currentUser.uid) {
      throw Exception('لا يمكنك استخدام رمزك الخاص');
    }

    final batch = db.batch();

    batch.update(myRef, {
      'invitedBy': inviter.id,
      'invitationCodeUsed': code.trim().toUpperCase(),
    });

    batch.update(inviter.reference, {
      'invitedCount': FieldValue.increment(1),
    });

    await batch.commit();
  }
}
