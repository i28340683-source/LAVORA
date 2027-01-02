import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'home_screen.dart';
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

  Future<UserCredential> _signInWithNetworkRetry({
    required String email,
    required String password,
  }) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException catch (error) {
        if (error.code != 'network-request-failed' || attempt >= 2) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
      }
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _loadProfileWithNetworkRetry(
    String uid,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get();
      } on FirebaseException catch (error) {
        if (error.code != 'unavailable' || attempt >= 2) rethrow;
        try {
          await FirebaseFirestore.instance.enableNetwork();
        } catch (_) {
          // The next read will report the original connection failure if still offline.
        }
        await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
      }
    }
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
      final credential = await _signInWithNetworkRetry(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw StateError('لم يتم إرجاع حساب المستخدم بعد تسجيل الدخول.');
      }

      final profile = await _loadProfileWithNetworkRetry(user.uid);

      if (!mounted) return;
      if (!profile.exists) {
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
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('LAVORA sign-in auth error: ${e.code} - ${e.message}');
      final authMessage = switch (e.code) {
        'unauthorized-domain' => 'نطاق الموقع غير مسموح في Firebase. يجب اعتماد نطاق الموقع في إعدادات Firebase Authentication.',
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'بيانات الدخول غير صحيحة أو لا يوجد حساب بهذا البريد. تأكد من البريد وكلمة المرور.',
        'invalid-email' => 'صيغة البريد الإلكتروني غير صحيحة.',
        'user-disabled' => 'هذا الحساب موقوف. تواصل مع خدمة العملاء.',
        'too-many-requests' => 'محاولات كثيرة. انتظر قليلاً ثم حاول مجدداً.',
        'operation-not-allowed' => 'تسجيل الدخول بالبريد غير مفعّل في إعدادات Firebase.',
        'network-request-failed' => 'تعذر الاتصال بخدمة تسجيل الدخول. تحقق من الإنترنت وحاول مجدداً.',
        'invalid-api-key' || 'app-not-authorized' => 'إعدادات ربط Firebase للموقع غير صحيحة.',
        _ => 'تعذر تسجيل الدخول. رمز الخطأ: ${e.code}',
      };
      showMessage(authMessage);
    } on FirebaseException catch (e) {
      debugPrint('LAVORA login profile error: ${e.plugin}/${e.code} - ${e.message}');
      final message = switch (e.code) {
        'permission-denied' => 'تم تسجيل الدخول، لكن Firebase يمنع قراءة ملف الحساب. نحتاج إصلاح صلاحيات Firestore.',
        'unavailable' => 'خدمة Firebase غير متاحة الآن. تحقق من الإنترنت وحاول مجدداً.',
        'not-found' => 'قاعدة بيانات ملف الحساب غير موجودة في مشروع Firebase الحالي.',
        _ => 'تعذر تحميل ملف الحساب من Firebase (${e.code}).'
      };
      showMessage(message);
    } catch (e, stackTrace) {
      debugPrint('LAVORA unexpected login error: $e');
      debugPrintStack(stackTrace: stackTrace);
      showMessage('تم الاتصال بالحساب لكن تعذر إكمال الدخول. رمز الخطأ: ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> loginWithGoogle() async {
    if (!kIsWeb) {
      showMessage('تسجيل Google على Android يحتاج إعداد Google Sign-In الأصلي. استخدم Chrome حالياً.');
      return;
    }
    if (!widget.firebaseReady) {
      showMessage('ربط Firebase غير مكتمل بعد. لا يمكن تسجيل الدخول حالياً.');
      return;
    }
    setState(() => loading = true);
    try {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      final credential = await FirebaseAuth.instance.signInWithPopup(provider);
      final user = credential.user;
      if (user == null) {
        throw StateError('لم يتم إرجاع حساب Google بعد تسجيل الدخول.');
      }
      final profile = await _loadProfileWithNetworkRetry(user.uid);
      if (!mounted) return;
      if (!profile.exists) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RegisterScreen(
              firebaseReady: widget.firebaseReady,
              initialEmail: user.email ?? '',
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
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    } on FirebaseAuthException catch (error) {
      debugPrint('LAVORA Google sign-in error: ${error.code} - ${error.message}');
      final message = switch (error.code) {
        'operation-not-allowed' => 'تسجيل Google غير مفعّل في Firebase Authentication.',
        'unauthorized-domain' => 'أضف نطاق LAVORA إلى النطاقات المسموحة في Firebase Authentication.',
        'popup-closed-by-user' => 'أغلقت نافذة Google قبل إكمال تسجيل الدخول.',
        'popup-blocked' => 'منع Chrome نافذة Google المنبثقة. اسمح بالنوافذ المنبثقة ثم أعد المحاولة.',
        'account-exists-with-different-credential' => 'هذا البريد مرتبط بطريقة دخول أخرى. ادخل بالطريقة الأصلية أولاً.',
        'network-request-failed' => 'تعذر الاتصال. تحقق من الإنترنت وحاول مجدداً.',
        _ => 'تعذر تسجيل الدخول عبر Google (${error.code}).',
      };
      showMessage(message);
    } catch (error, stackTrace) {
      debugPrint('LAVORA Google sign-in unexpected error: $error');
      debugPrintStack(stackTrace: stackTrace);
      showMessage('تعذر إكمال تسجيل الدخول عبر Google حالياً.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> loginWithFacebook() async {
    if (!kIsWeb) {
      showMessage('تسجيل Facebook سيُفعّل على نسخة Android بعد إعداد تطبيق Meta الأصلي. استخدم Chrome حالياً.');
      return;
    }
    if (!widget.firebaseReady) {
      showMessage('ربط Firebase غير مكتمل بعد. لا يمكن تسجيل الدخول حالياً.');
      return;
    }

    setState(() => loading = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithPopup(
        FacebookAuthProvider(),
      );
      final user = credential.user;
      if (user == null) {
        throw StateError('لم يتم إرجاع حساب Facebook بعد تسجيل الدخول.');
      }

      final profile = await _loadProfileWithNetworkRetry(user.uid);
      if (!mounted) return;
      if (!profile.exists) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RegisterScreen(
              firebaseReady: widget.firebaseReady,
              initialEmail: user.email ?? '',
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
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    } on FirebaseAuthException catch (error) {
      debugPrint('LAVORA Facebook sign-in error: ${error.code} - ${error.message}');
      final message = switch (error.code) {
        'operation-not-allowed' => 'تسجيل Facebook غير مفعّل بعد في Firebase Authentication.',
        'unauthorized-domain' => 'يجب إضافة نطاق LAVORA الحالي إلى النطاقات المسموحة في Firebase.',
        'account-exists-with-different-credential' => 'هذا البريد مرتبط بطريقة دخول أخرى. ادخل بالطريقة الأصلية أولاً، ثم اربط Facebook من إعدادات الحساب.',
        'popup-closed-by-user' => 'تم إغلاق نافذة Facebook قبل إكمال تسجيل الدخول.',
        'popup-blocked' => 'Chrome منع نافذة Facebook. اسمح بالنوافذ المنبثقة ثم حاول مجدداً.',
        'network-request-failed' => 'تعذر الاتصال. تحقق من الإنترنت وحاول مجدداً.',
        _ => 'تعذر تسجيل الدخول عبر Facebook (${error.code}).',
      };
      showMessage(message);
    } catch (error, stackTrace) {
      debugPrint('LAVORA Facebook sign-in unexpected error: $error');
      debugPrintStack(stackTrace: stackTrace);
      showMessage('تعذر إكمال تسجيل الدخول عبر Facebook حالياً.');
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
              if (kIsWeb) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: loading ? null : loginWithGoogle,
                  icon: const Icon(Icons.login, color: Color(0xFF4285F4)),
                  label: const Text('المتابعة باستخدام Google'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: loading ? null : loginWithFacebook,
                  icon: const Icon(Icons.facebook, color: Color(0xFF1877F2)),
                  label: const Text('المتابعة باستخدام Facebook'),
                ),
              ],
            ],
          ),
        ),
      );
}
