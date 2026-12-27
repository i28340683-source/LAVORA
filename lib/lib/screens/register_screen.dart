import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lavora/lib/invitation_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.firebaseReady,
    this.initialEmail = '',
  });
  final bool firebaseReady;
  final String initialEmail;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final inviteCode = TextEditingController();
  bool loading = false;

  @override
  void initState() {
    super.initState();
    email.text = widget.initialEmail;
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> register() async {
    if (!widget.firebaseReady) {
      showMessage('إعداد Firebase غير مكتمل بعد.');
      return;
    }
    final normalizedEmail = email.text.trim();
    final normalizedInviteCode = inviteCode.text.trim().toUpperCase();
    if (normalizedEmail.isEmpty) {
      showMessage('أدخل البريد الإلكتروني.');
      return;
    }

    final existingUser = FirebaseAuth.instance.currentUser;
    if (existingUser == null && password.text.isEmpty) {
      showMessage('أدخل كلمة المرور.');
      return;
    }
    if (existingUser == null && password.text.length < 6) {
      showMessage('كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      return;
    }
    if (existingUser != null &&
        (existingUser.email ?? '').toLowerCase() != normalizedEmail.toLowerCase()) {
      showMessage('يوجد حساب آخر مسجل الدخول. سجّل الخروج أولاً ثم أعد المحاولة.');
      return;
    }

    setState(() => loading = true);
    try {
      await InvitationService().validateInvitationCode(normalizedInviteCode);

      // Reuse an authenticated account if its backend profile still needs
      // completion; do not try to create the same email a second time.
      if (existingUser == null) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: normalizedEmail,
          password: password.text,
        );
      }
      await InvitationService().completeRegistration(normalizedInviteCode);

      if (!mounted) return;
      showMessage('تم إنشاء الحساب بنجاح');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر التسجيل: ' + e.code));
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      showMessage(
        message.isEmpty
            ? 'تعذر إكمال ملف الحساب. بقي الحساب مسجلاً؛ أعد المحاولة من هذه الصفحة.'
            : '$message\nإذا كان الحساب قد أُنشئ، أعد المحاولة لإكمال ملفه.',
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    inviteCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('إنشاء حساب LAVORA')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!widget.firebaseReady)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'إعداد Firebase غير مكتمل. لن يتم إنشاء حساب قبل ربط قاعدة البيانات.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
            ),
            const SizedBox(height: 12),
            if (!widget.firebaseReady || FirebaseAuth.instance.currentUser == null)
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'كلمة المرور'),
              ),
            const SizedBox(height: 20),
            TextField(
              controller: inviteCode,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'رمز الدعوة (اختياري)',
                hintText: 'مثال LAV-...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 25),
            ElevatedButton(
              onPressed: loading ? null : register,
              child: Text(loading ? 'جاري التسجيل...' : 'إنشاء / إكمال الحساب'),
            ),
          ],
        ),
      );
}
