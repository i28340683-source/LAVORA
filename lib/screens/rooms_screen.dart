import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:uuid/uuid.dart';

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  bool creating = false;
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> createRoom() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إنشاء غرفة صوتية'),
        content: TextField(controller: controller, autofocus: true, maxLength: 60,
          decoration: const InputDecoration(labelText: 'اسم الغرفة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('إنشاء')),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.trim().length < 2) return;
    setState(() => creating = true);
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('createRoom')
          .call(<String, dynamic>{'title': title.trim()});
      final data = Map<String, dynamic>.from(result.data as Map);
      if (data['roomId'] is! String) throw StateError('Missing room ID');
      final hostUid = FirebaseAuth.instance.currentUser?.uid;
      if (hostUid != null) {
        await joinRoom(data['roomId'] as String, title.trim(), hostUid);
      } else {
        message('تم إنشاء الغرفة. سجّل الدخول للدخول إليها.');
      }
    } on FirebaseFunctionsException catch (e) {
      message(e.message ?? 'تعذر إنشاء الغرفة.');
    } catch (_) {
      message('تعذر إنشاء الغرفة. تحقق من اتصال الخادم.');
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  Future<void> joinRoom(String roomId, String title, String hostUid) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { message('سجّل الدخول أولاً.'); return; }
    Room? liveRoom;
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('createRoomToken')
          .call(<String, dynamic>{'roomId': roomId});
      final data = Map<String, dynamic>.from(result.data as Map);
      final serverUrl = data['serverUrl'] as String?;
      final token = data['token'] as String?;
      final canPublish = data['canPublish'] == true;
      if (serverUrl == null || token == null) throw StateError('Missing LiveKit credentials');
      liveRoom = Room();
      await liveRoom.connect(serverUrl, token);
      if (!mounted) { await liveRoom.disconnect(); return; }
      await Navigator.push(context, MaterialPageRoute(builder: (_) => _LiveRoomPage(
        room: liveRoom!, roomId: roomId, title: title, isHost: hostUid == user.uid,
        canPublish: canPublish,
        onClose: hostUid == user.uid ? () => closeRoom(roomId) : null,
      )));
    } on FirebaseFunctionsException catch (e) {
      if (liveRoom != null) await liveRoom.disconnect();
      message(e.message ?? 'تعذر دخول الغرفة.');
    } catch (_) {
      if (liveRoom != null) await liveRoom.disconnect();
      message('تعذر الاتصال الصوتي. تحقق من إعداد LiveKit والإنترنت.');
    }
  }

  Future<void> closeRoom(String roomId) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('closeRoom')
          .call(<String, dynamic>{'roomId': roomId});
      message('تم إغلاق الغرفة.');
    } on FirebaseFunctionsException catch (e) {
      message(e.message ?? 'تعذر إغلاق الغرفة.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الغرف الصوتية - LAVORA'), centerTitle: true,
      actions: [IconButton(tooltip: 'إنشاء غرفة', onPressed: creating ? null : createRoom,
        icon: const Icon(Icons.add_circle_outline))]),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: creating ? null : createRoom, icon: const Icon(Icons.add),
      label: Text(creating ? 'يرجى الانتظار' : 'إنشاء غرفة')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('rooms')
          .where('status', isEqualTo: 'open').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الغرف. تحقق من إعداد Firestore.'));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final rooms = snapshot.data?.docs ?? [];
        if (rooms.isEmpty) return const Center(child: Padding(
          padding: EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.headphones, size: 64, color: Colors.amber), SizedBox(height: 14),
            Text('لا توجد غرف مباشرة الآن'), SizedBox(height: 6),
            Text('أنشئ أول غرفة وابدأ اللقاء الصوتي.'),
          ])));
        return ListView.builder(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          itemCount: rooms.length, itemBuilder: (context, index) {
            final doc = rooms[index];
            final data = doc.data();
            final title = (data['title'] ?? 'غرفة LAVORA').toString();
            final hostUid = (data['hostUid'] ?? '').toString();
            return Card(margin: const EdgeInsets.only(bottom: 12), child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.mic, color: Colors.amber)),
              title: Text(title),
              subtitle: Text('المضيف: ${data['hostName'] ?? 'مضيف LAVORA'}'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 18),
              onTap: () => joinRoom(doc.id, title, hostUid),
            ));
          });
      }),
  );
}

class _LiveRoomPage extends StatefulWidget {
  const _LiveRoomPage({required this.room, required this.roomId, required this.title, required this.isHost,
    required this.canPublish, required this.onClose});
  final Room room;
  final String roomId;
  final String title;
  final bool isHost;
  final bool canPublish;
  final Future<void> Function()? onClose;
  @override
  State<_LiveRoomPage> createState() => _LiveRoomPageState();
}

class _LiveRoomPageState extends State<_LiveRoomPage> {
  bool microphoneOn = false;
  bool leaving = false;
  int micRewardSeconds = 0;
  bool micRewardClaimed = false;
  Timer? micRewardHeartbeat;
  bool micRewardSessionStarted = false;

  @override
  void initState() {
    super.initState();
    if (widget.isHost) _refreshMicRewardStatus();
  }

  Future<void> _refreshMicRewardStatus() async {
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('getMicRewardStatus').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        micRewardSeconds = (data['accumulatedSeconds'] as num? ?? 0).toInt();
        micRewardClaimed = data['rewarded'] == true;
      });
    } catch (_) {}
  }

  String _micTime(int seconds) {
    final safe = seconds.clamp(0, 7200);
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final remaining = safe % 60;
    return hours > 0
        ? '$hours ساعة و $minutes دقيقة'
        : minutes > 0 ? '$minutes دقيقة' : '$remaining ثانية';
  }

  Widget _hostDailyMicTask() {
    const target = 7200;
    final progress = (micRewardSeconds / target).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.task_alt, color: Colors.amber),
            const SizedBox(width: 8),
            const Expanded(child: Text('مهام المضيف اليومية',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            Text(micRewardClaimed ? 'مكتملة' : '${(progress * 100).round()}%'),
          ]),
          const SizedBox(height: 10),
          const Text('شغّل المايك لمدة ساعتين اليوم'),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 9),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(micRewardClaimed
                ? 'أنجزت المهمة اليوم!'
                : '${_micTime(micRewardSeconds)} من ساعتين')),
            const Text('50,000 كوينز',
              style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          ]),
          if (micRewardClaimed)
            const Padding(padding: EdgeInsets.only(top: 6),
              child: Text('تمت إضافة مكافأتك إلى المحفظة.')),
        ]),
      ),
    );
  }

  Future<void> _stopMicRewardSession() async {
    micRewardHeartbeat?.cancel();
    micRewardHeartbeat = null;
    if (!micRewardSessionStarted) return;
    micRewardSessionStarted = false;
    try {
      await FirebaseFunctions.instance.httpsCallable('stopMicRewardSession').call();
    } catch (_) {}
  }

  Future<void> toggleMicrophone() async {
    final next = !microphoneOn;
    try {
      await widget.room.localParticipant?.setMicrophoneEnabled(next);
      if (next && widget.isHost) {
        try {
          await FirebaseFunctions.instance.httpsCallable('startMicRewardSession')
              .call({'roomId': widget.roomId});
          micRewardSessionStarted = true;
          await _refreshMicRewardStatus();
          micRewardHeartbeat?.cancel();
          micRewardHeartbeat = Timer.periodic(const Duration(seconds: 60), (_) async {
            if (!micRewardSessionStarted || !microphoneOn) return;
            try {
              final result = await FirebaseFunctions.instance
                  .httpsCallable('heartbeatMicRewardSession').call();
              final data = Map<String, dynamic>.from(result.data as Map);
              if (mounted) setState(() {
                micRewardSeconds = (data['accumulatedSeconds'] as num? ?? micRewardSeconds).toInt();
                if (data['rewarded'] == true) micRewardClaimed = true;
              });
              if (data['rewardedNow'] == true && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('مبروك! حصلت على 50,000 كوينز لإكمال ساعتين مايك اليوم.')));
              }
            } catch (_) {}
          });
        } catch (_) {
          await widget.room.localParticipant?.setMicrophoneEnabled(false);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر بدء احتساب ساعات المايك.')));
          return;
        }
      } else if (!next && widget.isHost) {
        await _stopMicRewardSession();
      }
      if (mounted) setState(() => microphoneOn = next);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تغيير حالة الميكروفون. تحقق من الإذن.')));
    }
  }

  Future<void> leave() async {
    if (leaving) return;
    setState(() => leaving = true);
    if (microphoneOn) {
      try { await widget.room.localParticipant?.setMicrophoneEnabled(false); } catch (_) {}
      microphoneOn = false;
    }
    await _stopMicRewardSession();
    await widget.room.disconnect();
    if (mounted) Navigator.pop(context);
  }

  Future<void> sendGift() async {
    try {
      final catalogResult = await FirebaseFunctions.instance.httpsCallable('getGiftCatalog').call();
      final catalogData = Map<String, dynamic>.from(catalogResult.data as Map);
      final gifts = (catalogData['gifts'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!mounted) return;
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('إرسال هدية للمضيف'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(mainAxisSize: MainAxisSize.min, children: gifts.map((gift) =>
              ListTile(
                leading: const Icon(Icons.card_giftcard, color: Colors.amber),
                title: Text((gift['name'] ?? '').toString()),
                trailing: Text('${gift['coins']} كوينز'),
                onTap: () => Navigator.pop(dialogContext, gift),
              )).toList(),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'))],
        ),
      );
      if (selected == null) return;
      final requestId = const Uuid().v4();
      await FirebaseFunctions.instance.httpsCallable('sendRoomGift').call({
        'roomId': widget.roomId,
        'giftId': selected['id'],
        'requestId': requestId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تم إرسال ${selected['name']} بنجاح.'),
      ));
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر إرسال الهدية.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الاتصال بخدمة الهدايا.')),
      );
    }
  }

  Future<void> manageSpeaker(bool enabled, [String? selectedUid]) async {
    if (!widget.isHost) return;
    String? targetUid = selectedUid;
    if (targetUid == null) {
      final controller = TextEditingController();
      targetUid = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('منح مقعد متحدث'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'UID المستخدم'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('منح المقعد')),
          ],
        ),
      );
      controller.dispose();
    }
    if (targetUid == null || targetUid.trim().isEmpty) return;
    try {
      await FirebaseFunctions.instance.httpsCallable('setRoomSpeaker').call({
        'roomId': widget.roomId,
        'targetUid': targetUid.trim(),
        'enabled': enabled,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(enabled
            ? 'تم منح المقعد. على المستخدم إعادة دخول الغرفة لتفعيل الميكروفون.'
            : 'تمت إزالة مقعد المتحدث.'),
      ));
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر تحديث مقعد المتحدث.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الاتصال بالخادم.')),
      );
    }
  }
  @override
  void dispose() { micRewardHeartbeat?.cancel(); unawaited(_stopMicRewardSession()); widget.room.disconnect(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        if (!widget.isHost)
          IconButton(
            tooltip: 'إرسال هدية',
            onPressed: sendGift,
            icon: const Icon(Icons.card_giftcard),
          ),
      ],
    ),
    body: Center(child: Padding(padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.graphic_eq, size: 88, color: Colors.amber), const SizedBox(height: 18),
        if (widget.isHost) ...[_hostDailyMicTask(), const SizedBox(height: 12)],
        Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8), Text(widget.isHost ? 'أنت مضيف الغرفة' : 'أنت مستمع في الغرفة'),
        const SizedBox(height: 16),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            final speakers = (data?['speakers'] as List? ?? []).map((e) => e.toString()).toList();
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Expanded(child: Text('مقاعد المتحدثين',
                      style: TextStyle(fontWeight: FontWeight.bold))),
                    if (widget.isHost)
                      IconButton(
                        tooltip: 'منح مقعد',
                        onPressed: () => manageSpeaker(true),
                        icon: const Icon(Icons.person_add_alt_1),
                      ),
                  ]),
                  if (speakers.isEmpty)
                    const Text('لا يوجد متحدثون حالياً.')
                  else
                    ...speakers.map((uid) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.mic, color: Colors.amber),
                      title: Text(uid == FirebaseAuth.instance.currentUser?.uid
                          ? 'أنت' : 'مستخدم'),
                      subtitle: SelectableText(uid),
                      trailing: widget.isHost &&
                              uid != FirebaseAuth.instance.currentUser?.uid
                          ? IconButton(
                              tooltip: 'إزالة المقعد',
                              onPressed: () => manageSpeaker(false, uid),
                              icon: const Icon(Icons.person_remove_alt_1),
                            )
                          : null,
                    )),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const SizedBox(height: 14),
        if (widget.canPublish) FilledButton.icon(onPressed: toggleMicrophone,
          icon: Icon(microphoneOn ? Icons.mic : Icons.mic_off),
          label: Text(microphoneOn ? 'إيقاف الميكروفون' : 'تشغيل الميكروفون'))
        else const Text('أنت مستمع. سيُتاح الميكروفون عند منحك مقعد متحدث.'),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: leaving ? null : leave,
          icon: const Icon(Icons.call_end), label: const Text('مغادرة الغرفة')),
        if (widget.isHost && widget.onClose != null) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: () async { await widget.onClose!(); if (mounted) await leave(); },
            child: const Text('إغلاق الغرفة نهائياً')),
        ],
      ]))),
  );
}
