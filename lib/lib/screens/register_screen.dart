import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../invitation_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.firebaseReady});
  final bool firebaseReady;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final inviteCode = TextEditingController();
  bool loading = false;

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

    if (normalizedEmail.isEmpty || password.text.isEmpty) {
      showMessage('أدخل البريد الإلكتروني وكلمة المرور');
      return;
    }
    if (password.text.length < 6) {
      showMessage('كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      return;
    }

    setState(() => loading = true);
    try {
      // Check the invitation first so an invalid code cannot create an
      // Authentication account without a matching user profile.
      await InvitationService().validateInvitationCode(normalizedInviteCode);

      final result = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password.text,
      );
      final uid = result.user!.uid;

      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'email': normalizedEmail,
        'role': 'user',
        'accountStatus': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'inviteCode': InvitationService().generateCode(uid),
        'invitedCount': 0,
        'invitationRewards': 0,
      });

      if (normalizedInviteCode.isNotEmpty) {
        await InvitationService().applyInvitationCode(normalizedInviteCode);
      }

      if (!mounted) return;
      showMessage('تم إنشاء الحساب بنجاح');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر التسجيل: ' + e.code));
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      showMessage(message.isEmpty ? 'تعذر إكمال التسجيل. حاول مرة أخرى.' : message);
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
                hintText: 'مثال LAV-82741',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 25),
            ElevatedButton(
              onPressed: loading ? null : register,
              child: Text(loading ? 'جاري التسجيل...' : 'إنشاء حساب'),
            ),
          ],
        ),
      );
}
