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

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final email = TextEditingController();
  final password = TextEditingController();
  final phone = TextEditingController();
  final smsCode = TextEditingController();
  final inviteCode = TextEditingController();
  bool loading = false;
  bool codeSent = false;
  String? verificationId;
  int? resendToken;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this);
    email.text = widget.initialEmail;
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> registerEmail() async {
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

    var user = FirebaseAuth.instance.currentUser;
    if (user == null && password.text.length < 6) {
      showMessage('كلمة المرور يجب أن تكون 6 أحرف على الأقل.');
      return;
    }
    if (user != null &&
        (user.email ?? '').toLowerCase() != normalizedEmail.toLowerCase()) {
      showMessage('يوجد حساب آخر مسجل الدخول. سجّل الخروج أولاً ثم أعد المحاولة.');
      return;
    }

    setState(() => loading = true);
    try {
      await InvitationService().validateInvitationCode(normalizedInviteCode);
      if (user == null) {
        final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: normalizedEmail,
          password: password.text,
        );
        user = credential.user;
      }
      if (user == null) {
        throw StateError('تعذر إنشاء حساب البريد الإلكتروني.');
      }

      await user.reload();
      user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw StateError('تعذر استعادة جلسة الحساب.');
      }
      if (!user.emailVerified) {
        await user.sendEmailVerification();
        showMessage('أرسلنا رابط تأكيد إلى بريدك. افتح الرسالة وأكد البريد، ثم ارجع واضغط إكمال التسجيل.');
        return;
      }

      await InvitationService().completeRegistration(normalizedInviteCode);
      if (!mounted) return;
      showMessage('تم إنشاء الحساب بنجاح.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر التسجيل: ' + e.code));
    } catch (e) {
      showMessage(
        '${e.toString().replaceFirst('Exception: ', '')}\n'
        'إذا أكدت بريدك بالفعل، اضغط إكمال التسجيل مرة أخرى.',
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> sendPhoneCode({bool resend = false}) async {
    if (!widget.firebaseReady) {
      showMessage('إعداد Firebase غير مكتمل بعد.');
      return;
    }
    final phoneNumber = phone.text.trim().replaceAll(' ', '');
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phoneNumber)) {
      showMessage('اكتب الرقم مع رمز الدولة، مثال: +961XXXXXXXX.');
      return;
    }

    setState(() => loading = true);
    try {
      await InvitationService().validateInvitationCode(inviteCode.text);
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resend ? resendToken : null,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          await finishPhoneRegistration(credential);
        },
        verificationFailed: (FirebaseAuthException error) {
          showMessage(error.message ?? 'تعذر إرسال رمز التحقق.');
          if (mounted) setState(() => loading = false);
        },
        codeSent: (String id, int? token) {
          if (!mounted) return;
          setState(() {
            verificationId = id;
            resendToken = token;
            codeSent = true;
            loading = false;
          });
          showMessage('أرسلنا رمز التحقق برسالة SMS.');
        },
        codeAutoRetrievalTimeout: (String id) {
          verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر إرسال الرمز: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> confirmPhoneCode() async {
    final id = verificationId;
    final code = smsCode.text.trim();
    if (id == null || code.length < 6) {
      showMessage('أدخل رمز SMS المكوّن من 6 أرقام.');
      return;
    }
    setState(() => loading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: id,
        smsCode: code,
      );
      await finishPhoneRegistration(credential);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('رمز التحقق غير صحيح: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> finishPhoneRegistration(PhoneAuthCredential credential) async {
    try {
      await FirebaseAuth.instance.signInWithCredential(credential);
      await InvitationService().completeRegistration(inviteCode.text);
      if (!mounted) return;
      showMessage('تم تأكيد رقم الهاتف وإنشاء الحساب بنجاح.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر تأكيد رقم الهاتف: ' + e.code));
    } catch (e) {
      showMessage(
        '${e.toString().replaceFirst('Exception: ', '')}\n'
        'إذا تم تأكيد الرقم، أعد المحاولة لإكمال إنشاء الملف.',
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    tabs.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    smsCode.dispose();
    inviteCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('إنشاء حساب LAVORA'),
          bottom: TabBar(
            controller: tabs,
            tabs: const [
              Tab(icon: Icon(Icons.email_outlined), text: 'البريد الإلكتروني'),
              Tab(icon: Icon(Icons.phone_android), text: 'رقم الهاتف'),
            ],
          ),
        ),
        body: !widget.firebaseReady
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'إعداد Firebase غير مكتمل. أكمِل ربط Firebase أولاً لتفعيل التسجيل.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : TabBarView(
                controller: tabs,
                children: [
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'البريد الإلكتروني',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (FirebaseAuth.instance.currentUser == null)
                        TextField(
                          controller: password,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور (6 أحرف على الأقل)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: loading ? null : registerEmail,
                        child: Text(
                          loading ? 'يرجى الانتظار...' : 'تأكيد البريد / إكمال التسجيل',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'سنرسل رابط تأكيد إلى بريدك الإلكتروني قبل إنشاء ملف الحساب.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم الهاتف مع رمز الدولة',
                          hintText: '+961XXXXXXXX',
                          helperText: 'اكتب الرقم بالصيغة الدولية، مع علامة +',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 18),
                      if (codeSent) ...[
                        TextField(
                          controller: smsCode,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'رمز التحقق SMS',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: loading ? null : () => sendPhoneCode(resend: true),
                          child: const Text('إعادة إرسال الرمز'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: loading
                            ? null
                            : codeSent
                                ? confirmPhoneCode
                                : () => sendPhoneCode(),
                        child: Text(
                          loading
                              ? 'يرجى الانتظار...'
                              : codeSent
                                  ? 'تأكيد الرمز وإنشاء الحساب'
                                  : 'إرسال رمز التحقق',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'قد تطبق قيود ورسوم رسائل SMS حسب البلد ومزود الخدمة.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ],
              ),
      );

  Widget _inviteField() => TextField(
        controller: inviteCode,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'رمز الدعوة (اختياري)',
          border: OutlineInputBorder(),
        ),
      );
}
).hasMatch(phoneNumber)) {
      showMessage('اكتب الرقم مع رمز الدولة، مثال: +961XXXXXXXX.');
      return;
    }

    setState(() => loading = true);
    try {
      await InvitationService().validateInvitationCode(inviteCode.text);
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resend ? resendToken : null,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          await finishPhoneRegistration(credential);
        },
        verificationFailed: (FirebaseAuthException error) {
          showMessage(error.message ?? 'تعذر إرسال رمز التحقق.');
          if (mounted) setState(() => loading = false);
        },
        codeSent: (String id, int? token) {
          if (!mounted) return;
          setState(() {
            verificationId = id;
            resendToken = token;
            codeSent = true;
            loading = false;
          });
          showMessage('أرسلنا رمز التحقق برسالة SMS.');
        },
        codeAutoRetrievalTimeout: (String id) {
          verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر إرسال الرمز: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> confirmPhoneCode() async {
    final id = verificationId;
    final code = smsCode.text.trim();
    if (id == null || code.length < 6) {
      showMessage('أدخل رمز SMS المكوّن من 6 أرقام.');
      return;
    }
    setState(() => loading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: id,
        smsCode: code,
      );
      await finishPhoneRegistration(credential);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('رمز التحقق غير صحيح: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> finishPhoneRegistration(PhoneAuthCredential credential) async {
    try {
      await FirebaseAuth.instance.signInWithCredential(credential);
      await InvitationService().completeRegistration(inviteCode.text);
      if (!mounted) return;
      showMessage('تم تأكيد رقم الهاتف وإنشاء الحساب بنجاح.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر تأكيد رقم الهاتف: ' + e.code));
    } catch (e) {
      showMessage(
        '${e.toString().replaceFirst('Exception: ', '')}\n'
        'إذا تم تأكيد الرقم، أعد المحاولة لإكمال إنشاء الملف.',
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    tabs.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    smsCode.dispose();
    inviteCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('إنشاء حساب LAVORA'),
          bottom: TabBar(
            controller: tabs,
            tabs: const [
              Tab(icon: Icon(Icons.email_outlined), text: 'البريد الإلكتروني'),
              Tab(icon: Icon(Icons.phone_android), text: 'رقم الهاتف'),
            ],
          ),
        ),
        body: !widget.firebaseReady
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'إعداد Firebase غير مكتمل. أكمِل ربط Firebase أولاً لتفعيل التسجيل.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : TabBarView(
                controller: tabs,
                children: [
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'البريد الإلكتروني',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (FirebaseAuth.instance.currentUser == null)
                        TextField(
                          controller: password,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور (6 أحرف على الأقل)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: loading ? null : registerEmail,
                        child: Text(
                          loading ? 'يرجى الانتظار...' : 'تأكيد البريد / إكمال التسجيل',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'سنرسل رابط تأكيد إلى بريدك الإلكتروني قبل إنشاء ملف الحساب.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم الهاتف مع رمز الدولة',
                          hintText: '+961XXXXXXXX',
                          helperText: 'اكتب الرقم بالصيغة الدولية، مع علامة +',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 18),
                      if (codeSent) ...[
                        TextField(
                          controller: smsCode,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'رمز التحقق SMS',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: loading ? null : () => sendPhoneCode(resend: true),
                          child: const Text('إعادة إرسال الرمز'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: loading
                            ? null
                            : codeSent
                                ? confirmPhoneCode
                                : () => sendPhoneCode(),
                        child: Text(
                          loading
                              ? 'يرجى الانتظار...'
                              : codeSent
                                  ? 'تأكيد الرمز وإنشاء الحساب'
                                  : 'إرسال رمز التحقق',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'قد تطبق قيود ورسوم رسائل SMS حسب البلد ومزود الخدمة.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ],
              ),
      );

  Widget _inviteField() => TextField(
        controller: inviteCode,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'رمز الدعوة (اختياري)',
          border: OutlineInputBorder(),
        ),
      );
}
).hasMatch(phoneNumber)) {
      showMessage('اكتب الرقم مع رمز الدولة، مثال: +961XXXXXXXX.');
      return;
    }

    setState(() => loading = true);
    try {
      await InvitationService().validateInvitationCode(inviteCode.text);
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resend ? resendToken : null,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          await finishPhoneRegistration(credential);
        },
        verificationFailed: (FirebaseAuthException error) {
          showMessage(error.message ?? 'تعذر إرسال رمز التحقق.');
          if (mounted) setState(() => loading = false);
        },
        codeSent: (String id, int? token) {
          if (!mounted) return;
          setState(() {
            verificationId = id;
            resendToken = token;
            codeSent = true;
            loading = false;
          });
          showMessage('أرسلنا رمز التحقق برسالة SMS.');
        },
        codeAutoRetrievalTimeout: (String id) {
          verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر إرسال الرمز: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> confirmPhoneCode() async {
    final id = verificationId;
    final code = smsCode.text.trim();
    if (id == null || code.length < 6) {
      showMessage('أدخل رمز SMS المكوّن من 6 أرقام.');
      return;
    }
    setState(() => loading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: id,
        smsCode: code,
      );
      await finishPhoneRegistration(credential);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('رمز التحقق غير صحيح: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> finishPhoneRegistration(PhoneAuthCredential credential) async {
    try {
      await FirebaseAuth.instance.signInWithCredential(credential);
      await InvitationService().completeRegistration(inviteCode.text);
      if (!mounted) return;
      showMessage('تم تأكيد رقم الهاتف وإنشاء الحساب بنجاح.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر تأكيد رقم الهاتف: ' + e.code));
    } catch (e) {
      showMessage(
        '${e.toString().replaceFirst('Exception: ', '')}\n'
        'إذا تم تأكيد الرقم، أعد المحاولة لإكمال إنشاء الملف.',
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    tabs.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    smsCode.dispose();
    inviteCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('إنشاء حساب LAVORA'),
          bottom: TabBar(
            controller: tabs,
            tabs: const [
              Tab(icon: Icon(Icons.email_outlined), text: 'البريد الإلكتروني'),
              Tab(icon: Icon(Icons.phone_android), text: 'رقم الهاتف'),
            ],
          ),
        ),
        body: !widget.firebaseReady
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'إعداد Firebase غير مكتمل. أكمِل ربط Firebase أولاً لتفعيل التسجيل.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : TabBarView(
                controller: tabs,
                children: [
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'البريد الإلكتروني',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (FirebaseAuth.instance.currentUser == null)
                        TextField(
                          controller: password,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور (6 أحرف على الأقل)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: loading ? null : registerEmail,
                        child: Text(
                          loading ? 'يرجى الانتظار...' : 'تأكيد البريد / إكمال التسجيل',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'سنرسل رابط تأكيد إلى بريدك الإلكتروني قبل إنشاء ملف الحساب.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم الهاتف مع رمز الدولة',
                          hintText: '+961XXXXXXXX',
                          helperText: 'اكتب الرقم بالصيغة الدولية، مع علامة +',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 18),
                      if (codeSent) ...[
                        TextField(
                          controller: smsCode,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'رمز التحقق SMS',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: loading ? null : () => sendPhoneCode(resend: true),
                          child: const Text('إعادة إرسال الرمز'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: loading
                            ? null
                            : codeSent
                                ? confirmPhoneCode
                                : () => sendPhoneCode(),
                        child: Text(
                          loading
                              ? 'يرجى الانتظار...'
                              : codeSent
                                  ? 'تأكيد الرمز وإنشاء الحساب'
                                  : 'إرسال رمز التحقق',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'قد تطبق قيود ورسوم رسائل SMS حسب البلد ومزود الخدمة.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ],
              ),
      );

  Widget _inviteField() => TextField(
        controller: inviteCode,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'رمز الدعوة (اختياري)',
          border: OutlineInputBorder(),
        ),
      );
}
).hasMatch(phoneNumber)) {
      showMessage('اكتب الرقم مع رمز الدولة، مثال: +961XXXXXXXX.');
      return;
    }

    setState(() => loading = true);
    try {
      await InvitationService().validateInvitationCode(inviteCode.text);
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resend ? resendToken : null,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          await finishPhoneRegistration(credential);
        },
        verificationFailed: (FirebaseAuthException error) {
          showMessage(error.message ?? 'تعذر إرسال رمز التحقق.');
          if (mounted) setState(() => loading = false);
        },
        codeSent: (String id, int? token) {
          if (!mounted) return;
          setState(() {
            verificationId = id;
            resendToken = token;
            codeSent = true;
            loading = false;
          });
          showMessage('أرسلنا رمز التحقق برسالة SMS.');
        },
        codeAutoRetrievalTimeout: (String id) {
          verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر إرسال الرمز: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> confirmPhoneCode() async {
    final id = verificationId;
    final code = smsCode.text.trim();
    if (id == null || code.length < 6) {
      showMessage('أدخل رمز SMS المكوّن من 6 أرقام.');
      return;
    }
    setState(() => loading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: id,
        smsCode: code,
      );
      await finishPhoneRegistration(credential);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('رمز التحقق غير صحيح: ' + e.code));
      if (mounted) setState(() => loading = false);
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> finishPhoneRegistration(PhoneAuthCredential credential) async {
    try {
      await FirebaseAuth.instance.signInWithCredential(credential);
      await InvitationService().completeRegistration(inviteCode.text);
      if (!mounted) return;
      showMessage('تم تأكيد رقم الهاتف وإنشاء الحساب بنجاح.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? ('تعذر تأكيد رقم الهاتف: ' + e.code));
    } catch (e) {
      showMessage(
        '${e.toString().replaceFirst('Exception: ', '')}\n'
        'إذا تم تأكيد الرقم، أعد المحاولة لإكمال إنشاء الملف.',
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    tabs.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    smsCode.dispose();
    inviteCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('إنشاء حساب LAVORA'),
          bottom: TabBar(
            controller: tabs,
            tabs: const [
              Tab(icon: Icon(Icons.email_outlined), text: 'البريد الإلكتروني'),
              Tab(icon: Icon(Icons.phone_android), text: 'رقم الهاتف'),
            ],
          ),
        ),
        body: !widget.firebaseReady
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'إعداد Firebase غير مكتمل. أكمِل ربط Firebase أولاً لتفعيل التسجيل.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : TabBarView(
                controller: tabs,
                children: [
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'البريد الإلكتروني',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (FirebaseAuth.instance.currentUser == null)
                        TextField(
                          controller: password,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور (6 أحرف على الأقل)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: loading ? null : registerEmail,
                        child: Text(
                          loading ? 'يرجى الانتظار...' : 'تأكيد البريد / إكمال التسجيل',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'سنرسل رابط تأكيد إلى بريدك الإلكتروني قبل إنشاء ملف الحساب.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم الهاتف مع رمز الدولة',
                          hintText: '+961XXXXXXXX',
                          helperText: 'اكتب الرقم بالصيغة الدولية، مع علامة +',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _inviteField(),
                      const SizedBox(height: 18),
                      if (codeSent) ...[
                        TextField(
                          controller: smsCode,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: 'رمز التحقق SMS',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: loading ? null : () => sendPhoneCode(resend: true),
                          child: const Text('إعادة إرسال الرمز'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: loading
                            ? null
                            : codeSent
                                ? confirmPhoneCode
                                : () => sendPhoneCode(),
                        child: Text(
                          loading
                              ? 'يرجى الانتظار...'
                              : codeSent
                                  ? 'تأكيد الرمز وإنشاء الحساب'
                                  : 'إرسال رمز التحقق',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'قد تطبق قيود ورسوم رسائل SMS حسب البلد ومزود الخدمة.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ],
              ),
      );

  Widget _inviteField() => TextField(
        controller: inviteCode,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'رمز الدعوة (اختياري)',
          border: OutlineInputBorder(),
        ),
      );
}
