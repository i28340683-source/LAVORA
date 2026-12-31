import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Live room polls stored in Firestore. Each authenticated user gets one
/// immutable vote document, so results stream to everyone in the room.
class RoomPollPanel extends StatelessWidget {
  const RoomPollPanel({super.key, required this.roomId, required this.isHost});

  final String roomId;
  final bool isHost;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => _RoomPollDialog(roomId: roomId, isHost: isHost),
      ),
      icon: const Icon(Icons.how_to_vote_rounded),
      label: const Text('التصويت'),
    );
  }
}

class _RoomPollDialog extends StatefulWidget {
  const _RoomPollDialog({required this.roomId, required this.isHost});

  final String roomId;
  final bool isHost;

  @override
  State<_RoomPollDialog> createState() => _RoomPollDialogState();
}

class _RoomPollDialogState extends State<_RoomPollDialog> {
  final _question = TextEditingController();
  final List<TextEditingController> _options = [
    TextEditingController(),
    TextEditingController(),
  ];
  bool _saving = false;

  CollectionReference<Map<String, dynamic>> get _polls =>
      FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).collection('polls');

  @override
  void dispose() {
    _question.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  Future<void> _createPoll() async {
    final user = FirebaseAuth.instance.currentUser;
    final question = _question.text.trim();
    final options = _options.map((controller) => controller.text.trim())
        .where((value) => value.isNotEmpty).toList();
    if (user == null) {
      _showMessage('سجّل الدخول أولاً.');
      return;
    }
    if (question.length < 3 || options.length < 2 || options.length > 5) {
      _showMessage('اكتب سؤالاً وأدخل خيارين على الأقل (حتى 5 خيارات).');
      return;
    }
    if (options.toSet().length != options.length) {
      _showMessage('احذف الخيارات المكررة.');
      return;
    }
    setState(() => _saving = true);
    try {
      final active = await _polls.where('status', isEqualTo: 'open').limit(1).get();
      if (active.docs.isNotEmpty) {
        _showMessage('يوجد تصويت مفتوح بالفعل في هذه الغرفة.');
        return;
      }
      await _polls.add({
        'question': question,
        'options': options,
        'createdBy': user.uid,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) _showMessage('تم نشر التصويت داخل الغرفة.');
    } on FirebaseException catch (error) {
      _showMessage(error.code == 'permission-denied'
          ? 'لا تملك صلاحية إنشاء تصويت في هذه الغرفة.'
          : 'تعذر إنشاء التصويت. حاول مجدداً.');
    } catch (_) {
      _showMessage('تعذر إنشاء التصويت. تحقق من الاتصال.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _vote(String pollId, int optionIndex, bool alreadyVoted) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || alreadyVoted) return;
    try {
      await _polls.doc(pollId).collection('votes').doc(user.uid).set({
        'uid': user.uid,
        'optionIndex': optionIndex,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _showMessage(error.code == 'permission-denied'
          ? 'لقد صوّت مسبقاً أو أن التصويت أُغلق.'
          : 'تعذر تسجيل صوتك. حاول مجدداً.');
    } catch (_) {
      _showMessage('تعذر تسجيل صوتك.');
    }
  }

  Future<void> _closePoll(String pollId) async {
    try {
      await _polls.doc(pollId).update({
        'status': 'closed',
        'closedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      _showMessage('تعذر إغلاق التصويت.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final activePolls = _polls.where('status', isEqualTo: 'open').limit(1);
    return AlertDialog(
      title: const Row(children: [
        Icon(Icons.how_to_vote_rounded, color: Color(0xFFE7BD62)),
        SizedBox(width: 8),
        Text('تصويت الغرفة'),
      ]),
      content: SizedBox(
        width: 360,
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: activePolls.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('تعذر تحميل التصويت. تحقق من صلاحيات Firestore.');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.docs.isEmpty) {
              if (!widget.isHost) {
                return const Text('لا يوجد تصويت مفتوح حالياً في هذه الغرفة.');
              }
              return SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                    controller: _question,
                    maxLength: 180,
                    decoration: const InputDecoration(
                      labelText: 'سؤال التصويت',
                      hintText: 'ما رأيكم؟',
                    ),
                  ),
                  for (var index = 0; index < _options.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: TextField(
                        controller: _options[index],
                        maxLength: 60,
                        decoration: InputDecoration(labelText: 'الخيار ${index + 1}'),
                      ),
                    ),
                  if (_options.length < 5)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _options.add(TextEditingController())),
                        icon: const Icon(Icons.add),
                        label: const Text('إضافة خيار'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _createPoll,
                    icon: const Icon(Icons.publish_rounded),
                    label: Text(_saving ? 'جارٍ النشر...' : 'نشر التصويت'),
                  ),
                ]),
              );
            }

            final pollDoc = snapshot.data!.docs.first;
            final poll = pollDoc.data();
            final options = (poll['options'] as List? ?? []).map((e) => e.toString()).toList();
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _polls.doc(pollDoc.id).collection('votes').snapshots(),
              builder: (context, votesSnapshot) {
                final votes = votesSnapshot.data?.docs ?? [];
                final userId = FirebaseAuth.instance.currentUser?.uid;
                final ownVotes = userId == null ? <QueryDocumentSnapshot<Map<String, dynamic>>>[] : votes.where((v) => v.id == userId).toList();
                final ownVote = ownVotes.isEmpty ? null : ownVotes.first;
                final counts = List<int>.generate(options.length, (index) =>
                    votes.where((vote) => vote.data()['optionIndex'] == index).length);
                final total = votes.length;
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text((poll['question'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                      const SizedBox(height: 12),
                      for (var index = 0; index < options.length; index++) ...[
                        OutlinedButton(
                          onPressed: ownVote == null && poll['status'] == 'open'
                              ? () => _vote(pollDoc.id, index, false)
                              : null,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(options[index]),
                          ),
                        ),
                        const SizedBox(height: 3),
                        LinearProgressIndicator(
                          value: total == 0 ? 0 : counts[index] / total,
                          minHeight: 7,
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text('${counts[index]} صوت • ${total == 0 ? 0 : (counts[index] * 100 / total).round()}%',
                            style: const TextStyle(fontSize: 11)),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(ownVote == null
                          ? 'صوّت مرة واحدة فقط. النتائج تتحدث مباشرة.'
                          : 'تم تسجيل صوتك. شكراً لمشاركتك.',
                        style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      if (widget.isHost)
                        TextButton.icon(
                          onPressed: () => _closePoll(pollDoc.id),
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('إغلاق التصويت'),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق النافذة')),
      ],
    );
  }
}
