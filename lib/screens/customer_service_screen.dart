import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'support_inbox_screen.dart';

class CustomerServicePage extends StatelessWidget {
  const CustomerServicePage({super.key});

  static const Color _navy = Color(0xFF101B35);
  static const Color _teal = Color(0xFF48D7C4);
  static const Color _gold = Color(0xFFFFD58A);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      appBar: AppBar(
        title: const Text('خدمة العملاء'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: _SupportBackground()),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 28, 22, 26),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [Color(0xDD243F68), Color(0xDD14243F), Color(0xE6101B35)],
                    ),
                    border: Border.all(color: _teal.withOpacity(.42)),
                    boxShadow: [
                      BoxShadow(color: _teal.withOpacity(.12), blurRadius: 28, spreadRadius: 2),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _teal.withOpacity(.12),
                          border: Border.all(color: _teal.withOpacity(.65), width: 1.5),
                        ),
                        child: const Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(Icons.headset_mic_rounded, size: 58, color: _teal),
                            Positioned(
                              right: 13,
                              bottom: 15,
                              child: Icon(Icons.chat_bubble_rounded, size: 24, color: _gold),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'نحن هنا لمساعدتك',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'فريق خدمة عملاء LAVORA جاهز للاستماع إليك ومساعدتك.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, height: 1.6, color: Colors.white.withOpacity(.82)),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: _teal.withOpacity(.13),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: _teal.withOpacity(.35)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded, color: _teal, size: 18),
                            SizedBox(width: 8),
                            Text('مركز الدعم الرسمي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _InfoCard(
                  icon: Icons.support_agent_rounded,
                  title: 'مساعدة المستخدمين',
                  subtitle: 'للاستفسارات والمشكلات المتعلقة بحسابك واستخدام التطبيق.',
                ),
                const SizedBox(height: 12),
                _InfoCard(
                  icon: Icons.shield_outlined,
                  title: 'الأمان والخصوصية',
                  subtitle: 'يمكنك الإبلاغ عن مشكلة تتعلق بالسلامة أو إساءة الاستخدام.',
                ),
                const SizedBox(height: 12),
                _InfoCard(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'الشحن والمكافآت',
                  subtitle: 'للاستفسارات المتعلقة بالعملات والهدايا والمكافآت.',
                ),
                const SizedBox(height: 18),
                const _SupportRequestForm(),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SupportInboxPage()),
                  ),
                  icon: const Icon(Icons.inbox_outlined),
                  label: const Text('صندوق موظفي خدمة العملاء'),
                  style: OutlinedButton.styleFrom(foregroundColor: _teal),
                ),
                const SizedBox(height: 20),
                Text(
                  'LAVORA • صوتك يجمعنا',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(.55), letterSpacing: 1.2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xCC1A2A49),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(.09)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0x2248D7C4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF48D7C4)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 5),
                Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(.72), height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportBackground extends StatelessWidget {
  const _SupportBackground();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SupportBackgroundPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _SupportBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final base = Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF142846), Color(0xFF101B35), Color(0xFF17142D)],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, base);

    final glow = Paint()..color = const Color(0xFF48D7C4).withOpacity(.07);
    canvas.drawCircle(Offset(size.width * .92, size.height * .12), size.width * .42, glow);
    final purpleGlow = Paint()..color = const Color(0xFF9A79FF).withOpacity(.08);
    canvas.drawCircle(Offset(size.width * .04, size.height * .72), size.width * .48, purpleGlow);

    final line = Paint()
      ..color = const Color(0xFFB8D9E8).withOpacity(.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 7; i++) {
      final x = size.width * (i / 6);
      canvas.drawLine(Offset(x, 0), Offset(x - size.height * .15, size.height), line);
    }
    for (var i = 0; i < 10; i++) {
      final y = size.height * (i / 9);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


class _SupportRequestForm extends StatefulWidget {
  const _SupportRequestForm();

  @override
  State<_SupportRequestForm> createState() => _SupportRequestFormState();
}

class _SupportRequestFormState extends State<_SupportRequestForm> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final user = FirebaseAuth.instance.currentUser;
    final subject = _subject.text.trim();
    final message = _message.text.trim();

    if (user == null) {
      _notice('سجّل الدخول أولاً لإرسال طلب الدعم.');
      return;
    }
    if (subject.length < 2 || subject.length > 120) {
      _notice('اكتب عنواناً من حرفين إلى 120 حرفاً.');
      return;
    }
    if (message.length < 2 || message.length > 4000) {
      _notice('اكتب تفاصيل من حرفين إلى 4000 حرف.');
      return;
    }

    setState(() => _sending = true);
    try {
      await FirebaseFirestore.instance.collection('supportTickets').add({
        'uid': user.uid,
        'subject': subject,
        'message': message,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'open',
      });
      if (!mounted) return;
      _subject.clear();
      _message.clear();
      _notice('تم إرسال طلبك إلى فريق خدمة العملاء بنجاح.');
    } on FirebaseException catch (error) {
      _notice(error.code == 'permission-denied'
          ? 'لا يمكن إرسال الطلب حالياً. تحقق من تفعيل حسابك.'
          : 'تعذر إرسال الطلب. حاول مرة أخرى.');
    } catch (_) {
      _notice('تعذر الاتصال. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xDD1A2A49),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x5548D7C4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'أرسل طلباً إلى خدمة العملاء',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 7),
          Text(
            'اكتب مشكلتك وسنحتفظ بالطلب ليراجعه فريق الدعم.',
            style: TextStyle(color: Colors.white.withOpacity(.72), height: 1.5),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _subject,
            maxLength: 120,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'عنوان الطلب',
              hintText: 'مثال: مشكلة في الحساب',
              border: OutlineInputBorder(),
              counterStyle: TextStyle(color: Colors.white54),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _message,
            maxLength: 4000,
            minLines: 4,
            maxLines: 7,
            decoration: const InputDecoration(
              labelText: 'اشرح المشكلة',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
              counterStyle: TextStyle(color: Colors.white54),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded),
            label: Text(_sending ? 'جارٍ إرسال الطلب...' : 'إرسال طلب الدعم'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF238F86),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}
