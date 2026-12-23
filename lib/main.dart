
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LavoraFeatures {
  static final db = FirebaseFirestore.instance;
  static final auth = FirebaseAuth.instance;

  static String get uid => auth.currentUser!.uid;

  // صلاحيات الإدارة
  static const roles = [
    'user',
    'host',
    'agency',
    'agency_moderator',
    'BD',
    'admin',
    'super_admin',
  ];

  // التحقق من الصلاحيات
  static Future<bool> hasPermission(String permission) async {
    final user = await db.collection('users').doc(uid).get();
    final role = user.data()?['role'];

    if (role == 'super_admin') return true;

    final permissions =
        List<String>.from(user.data()?['permissions'] ?? []);

    return permissions.contains(permission);
  }

  // إنشاء غرفة
  static Future<void> createRoom({
    required String name,
    int microphones = 12,
    String background = 'default',
  }) async {
    if (microphones < 10 || microphones > 60) {
      throw Exception('عدد المايكات يجب أن يكون بين 10 و60');
    }

    await db.collection('rooms').add({
      'name': name,
      'ownerId': uid,
      'microphones': microphones,
      'background': background,
      'locked': false,
      'popular': false,
      'createdAt': FieldValue.serverTimestamp(),
      'participants': [],
      'gifts': 0,
    });
  }

  // قفل وفتح الغرفة
  static Future<void> lockRoom(String roomId, bool locked) async {
    if (!await hasPermission('lock_room')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('rooms').doc(roomId).update({
      'locked': locked,
    });
  }

  // تغيير خلفية الغرفة
  static Future<void> changeBackground(
      String roomId, String background) async {
    if (!await hasPermission('change_background')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('rooms').doc(roomId).update({
      'background': background,
    });
  }

  // تغيير عدد المايكات
  static Future<void> changeMicrophones(
      String roomId, int count) async {
    if (count < 10 || count > 60) {
      throw Exception('العدد غير مسموح');
    }

    if (!await hasPermission('change_microphones')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('rooms').doc(roomId).update({
      'microphones': count,
    });
  }

  // دخول الإدارة المخفي
  static Future<void> hiddenAdminEntry(String roomId) async {
    if (!await hasPermission('hidden_entry')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('rooms').doc(roomId)
        .collection('private_admin_access').doc(uid).set({
      'adminId': uid,
      'enteredAt': FieldValue.serverTimestamp(),
      'hidden': true,
    });
  }

  // إرسال هدية
  static Future<void> sendGift({
    required String receiverId,
    required String roomId,
    required String giftName,
    required int price,
  }) async {
    if (price <= 0) throw Exception('قيمة الهدية غير صحيحة');

    await db.runTransaction((transaction) async {
      final senderRef = db.collection('users').doc(uid);
      final receiverRef = db.collection('users').doc(receiverId);
      final sender = await transaction.get(senderRef);

      final coins = sender.data()?['coins'] ?? 0;

      if (coins < price) throw Exception('رصيدك غير كافٍ');

      transaction.update(senderRef, {
        'coins': coins - price,
      });

      final giftRef = db.collection('gift_transactions').doc();

      transaction.set(giftRef, {
        'senderId': uid,
        'receiverId': receiverId,
        'roomId': roomId,
        'giftName': giftName,
        'price': price,
        'createdAt': FieldValue.serverTimestamp(),
      });

      transaction.update(
        db.collection('rooms').doc(roomId),
        {'gifts': FieldValue.increment(price)},
      );
    });
  }

  // إضافة مكافأة للمضيف
  static Future<void> rewardHost(
      String hostId, int amount) async {
    if (!await hasPermission('reward_host')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('host_rewards').add({
      'hostId': hostId,
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
      'adminId': uid,
    });
  }

  // تغيير صلاحية المستخدم
  static Future<void> changeRole(
      String userId, String role) async {
    if (!roles.contains(role)) {
      throw Exception('الصلاحية غير صحيحة');
    }

    if (!await hasPermission('manage_roles')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('users').doc(userId).update({
      'role': role,
    });
  }

  // صندوق الانفجار
  static Future<void> createExplosion({
    required String roomId,
    required int amount,
  }) async {
    if (!await hasPermission('create_explosion')) {
      throw Exception('ليس لديك صلاحية');
    }

    await db.collection('rooms').doc(roomId)
        .collection('explosions').add({
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
      'adminId': uid,
    });
  }

  // أكياس الحظ
  static Future<void> createLuckyBag({
    required String roomId,
    required int coins,
    required int winners,
  }) async {
    await db.collection('rooms').doc(roomId)
        .collection('lucky_bags').add({
      'coins': coins,
      'winners': winners,
      'claimed': [],
      'createdAt': FieldValue.serverTimestamp(),
      'creatorId': uid,
    });
  }
}
