import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'home_screen.dart' as home;
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.firebaseReady});
  final bool firebaseReady;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool loading = false;

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> login() async {
    if (!widget.firebaseReady) {
      showMessage('ربط Firebase غير مكتمل بعد. لا يمكن تسجيل الدخول حالياً.');
      return;
    }
    final email = emailController.text.trim();
    final password = passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      showMessage('أدخل البريد الإلكتروني وكلمة المرور.');
      return;
    }

    setState(() => loading = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw StateError('لم يتم إرجاع حساب المستخدم بعد تسجيل الدخول.');
      }

      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;
      if (!profile.exists) {
        // Recover accounts where Firebase Authentication succeeded but the
        // trusted backend profile creation did not finish.
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RegisterScreen(
              firebaseReady: widget.firebaseReady,
              initialEmail: user.email ?? email,
            ),
          ),
        );
        return;
      }

      if (profile.data()?['accountStatus'] != 'active') {
        await FirebaseAuth.instance.signOut();
        showMessage('هذا الحساب غير نشط. يرجى التواصل مع خدمة العملاء.');
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const home.HomePage()),
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر تسجيل الدخول: ' + e.code));
    } catch (_) {
      showMessage('تعذر التحقق من ملف الحساب. تحقق من اتصال Firebase ثم أعد المحاولة.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> resetPassword() async {
    if (!widget.firebaseReady) {
      showMessage('ربط Firebase غير مكتمل بعد.');
      return;
    }
    final email = emailController.text.trim();
    if (email.isEmpty) {
      showMessage('اكتب بريدك الإلكتروني أولاً ثم اضغط نسيت كلمة المرور؟');
      return;
    }

    setState(() => loading = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      showMessage('إذا كان البريد مسجلاً، ستصلك رسالة لإعادة تعيين كلمة المرور.');
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'تعذر إرسال رسالة الاستعادة.');
    } catch (_) {
      showMessage('تعذر إرسال رسالة الاستعادة حالياً.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('LAVORA - تسجيل الدخول'),
          centerTitle: true,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 35),
              const Icon(Icons.mic, size: 85, color: Colors.amber),
              const SizedBox(height: 20),
              const Center(
                child: Text('أهلاً بك في لافورا', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(height: 30),
              if (!widget.firebaseReady)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'تنبيه: إعداد Firebase الخاص بالتطبيق غير موجود أو غير مكتمل. '
                      'واجهة التطبيق تفتح، لكن الحسابات وتسجيل الدخول لن يعملا حتى نضيف إعدادات المشروع.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'كلمة المرور',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) {
                  if (!loading) login();
                },
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: loading ? null : resetPassword,
                  child: const Text('نسيت كلمة المرور؟'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: loading ? null : login,
                  child: Text(loading ? 'يرجى الانتظار...' : 'تسجيل الدخول'),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: loading
                    ? null
                    : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => RegisterScreen(
                              firebaseReady: widget.firebaseReady,
                            ),
                          ),
                        ),
                child: const Text('إنشاء حساب جديد'),
              ),
            ],
          ),
        ),
      );
}
