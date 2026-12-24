
import 'package:cloud_firestore/cloud_firestore.dart';

class TargetService {
  static const int targetCoins = 100000;
  static const double targetUsd = 10;

  final _db = FirebaseFirestore.instance;

  Future<void> addTargetCoins(String uid, int coins) async {
    final ref = _db.collection('users').doc(uid);

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data() ?? {};

      int progress = (data['targetProgress'] ?? 0) as int;
      double wallet = ((data['walletUsd'] ?? 0) as num).toDouble();
      int closed = (data['targetsClosed'] ?? 0) as int;

      progress += coins;

      while (progress >= targetCoins) {
        progress -= targetCoins;
        wallet += targetUsd;
        closed++;
      }

      tx.set(ref, {
        'targetProgress': progress,
        'walletUsd': wallet,
        'targetsClosed': closed,
      }, SetOptions(merge: true));
    });
  }
}
