import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:lavora/invitation_service.dart';

const List<Map<String, String>> _profileCountries = [
  {'code':'LB','name':'لبنان','flag':'🇱🇧'},
  {'code':'SY','name':'سوريا','flag':'🇸🇾'},
  {'code':'EG','name':'مصر','flag':'🇪🇬'},
  {'code':'IQ','name':'العراق','flag':'🇮🇶'},
  {'code':'PS','name':'فلسطين','flag':'🇵🇸'},
  {'code':'JO','name':'الأردن','flag':'🇯🇴'},
  {'code':'SA','name':'السعودية','flag':'🇸🇦'},
  {'code':'AE','name':'الإمارات','flag':'🇦🇪'},
  {'code':'KW','name':'الكويت','flag':'🇰🇼'},
  {'code':'QA','name':'قطر','flag':'🇶🇦'},
  {'code':'BH','name':'البحرين','flag':'🇧🇭'},
  {'code':'OM','name':'عُمان','flag':'🇴🇲'},
  {'code':'YE','name':'اليمن','flag':'🇾🇪'},
  {'code':'SD','name':'السودان','flag':'🇸🇩'},
  {'code':'LY','name':'ليبيا','flag':'🇱🇾'},
  {'code':'TN','name':'تونس','flag':'🇹🇳'},
  {'code':'DZ','name':'الجزائر','flag':'🇩🇿'},
  {'code':'MA','name':'المغرب','flag':'🇲🇦'},
  {'code':'MR','name':'موريتانيا','flag':'🇲🇷'},
  {'code':'SO','name':'الصومال','flag':'🇸🇴'},
  {'code':'DJ','name':'جيبوتي','flag':'🇩🇯'},
  {'code':'KM','name':'جزر القمر','flag':'🇰🇲'},
  {'code':'IN','name':'الهند','flag':'🇮🇳'},
  {'code':'PK','name':'باكستان','flag':'🇵🇰'},
  {'code':'BD','name':'بنغلاديش','flag':'🇧🇩'},
];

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
  final displayName = TextEditingController();
  DateTime? birthDate;
  XFile? avatarImage;
  Uint8List? avatarBytes;
  String countryCode = 'LB';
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

  bool validateProfileDetails() {
    if (displayName.text.trim().length < 2) {
      showMessage('اكتب اسمك الظاهر (حرفان على الأقل).');
      return false;
    }
    if (birthDate == null) {
      showMessage('اختر تاريخ ميلادك: اليوم والشهر والسنة.');
      return false;
    }
    if (birthDate!.isAfter(DateTime.now())) {
      showMessage('تاريخ الميلاد غير صحيح.');
      return false;
    }
    return true;
  }

  int get calculatedAge {
    final date = birthDate!;
    final now = DateTime.now();
    return (now.year - date.year -
        ((now.month < date.month || (now.month == date.month && now.day < date.day)) ? 1 : 0)).toInt();
  }

  Future<void> chooseBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: birthDate ?? DateTime(2000, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'اختر تاريخ ميلادك',
      confirmText: 'تأكيد',
      cancelText: 'إلغاء',
    );
    if (picked != null && mounted) setState(() => birthDate = picked);
  }

  Future<void> chooseAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery, imageQuality: 82, maxWidth: 900,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      if (mounted) {
        setState(() {
          avatarImage = picked;
          avatarBytes = bytes;
        });
      }
    }
  }

  Future<String?> uploadAvatar(User user) async {
    final image = avatarImage;
    if (image == null) return null;
    final bytes = await image.readAsBytes();
    final ext = image.name.toLowerCase().split('.').last;
    final contentType = ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg';
    final ref = FirebaseStorage.instance.ref().child(
      'users/${user.uid}/avatar/register-${DateTime.now().millisecondsSinceEpoch}.${ext == 'png' || ext == 'webp' ? ext : 'jpg'}');
    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }

  Widget profileFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(child: Column(children: [
        InkWell(
          onTap: loading ? null : chooseAvatar,
          borderRadius: BorderRadius.circular(48),
          child: CircleAvatar(
            radius: 38,
            backgroundColor: const Color(0xFFE7BD62),
            backgroundImage: avatarBytes == null ? null : MemoryImage(avatarBytes!),
            child: avatarBytes == null
                ? const Icon(Icons.add_a_photo, size: 30, color: Color(0xFF321720))
                : null,
          ),
        ),
        const SizedBox(height: 5),
        Text(avatarImage == null ? 'إضافة صورة شخصية (اختياري)' : 'تم اختيار الصورة',
          style: const TextStyle(fontSize: 12)),
      ])),
      const SizedBox(height: 12),
      TextField(controller: displayName, maxLength: 40,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'الاسم الظاهر', prefixIcon: Icon(Icons.person_outline), border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        value: countryCode,
        decoration: const InputDecoration(labelText: 'من أي بلد أنت؟', prefixIcon: Icon(Icons.flag_outlined), border: OutlineInputBorder()),
        items: _profileCountries.map((c) => DropdownMenuItem(
          value: c['code'], child: Text('${c['flag']}  ${c['name']}'))).toList(),
        onChanged: loading ? null : (value) { if (value != null) setState(() => countryCode = value); },
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: loading ? null : chooseBirthDate,
        icon: const Icon(Icons.calendar_month),
        label: Text(birthDate == null ? 'تاريخ الميلاد: اليوم / الشهر / السنة' :
          'تاريخ الميلاد: ${birthDate!.day.toString().padLeft(2,'0')}/${birthDate!.month.toString().padLeft(2,'0')}/${birthDate!.year}'),
      ),
      const Text('تاريخ الميلاد الكامل خاص، ويظهر العمر فقط في الملف العام.',
        textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.grey)),
      const SizedBox(height: 14),
    ],
  );

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }


  Future<void> _completeProfileWithoutCloudFunction(String code, Map<String, dynamic> profile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('جلسة تسجيل الدخول غير موجودة.');
    if (code.trim().isNotEmpty) {
      throw StateError('إكمال التسجيل برمز الدعوة يتطلب تفعيل خدمة Firebase Functions.');
    }
    await user.reload();
    await user.getIdToken(true);
    final refreshedUser = FirebaseAuth.instance.currentUser;
    if (refreshedUser == null ||
        (!refreshedUser.emailVerified && refreshedUser.phoneNumber == null)) {
      throw StateError('يجب تأكيد البريد أو رقم الهاتف أولاً.');
    }
    final userProfileRef = FirebaseFirestore.instance.collection('users').doc(refreshedUser.uid);
    final existingProfile = await userProfileRef.get();
    if (!existingProfile.exists) {
      await userProfileRef.set({
        'uid': refreshedUser.uid,
        'role': 'user',
        'accountStatus': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'inviteCode': 'LAV-${refreshedUser.uid.toUpperCase()}',
        'invitedCount': 0,
        'invitationRewards': 0,
        ...profile,
      });
    } else if (existingProfile.data()?['accountStatus'] != 'active') {
      throw StateError('ملف الحساب موجود لكنه غير نشط. تواصل مع خدمة العملاء.');
    }
    await FirebaseFirestore.instance.collection('publicProfiles').doc(refreshedUser.uid).set({
      'uid': refreshedUser.uid,
      'displayName': profile['displayName'],
      'photoUrl': profile['photoUrl'] ?? '',
      'countryCode': countryCode,
      'age': calculatedAge,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _completeRegistration(String code) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('جلسة تسجيل الدخول غير موجودة.');
    // Refresh the ID token after email/SMS verification so callable Functions
    // receive the current email_verified / phone_number claims.
    await user.reload();
    await user.getIdToken(true);
    final refreshedUser = FirebaseAuth.instance.currentUser;
    if (refreshedUser == null) throw StateError('تعذر استعادة جلسة الحساب.');
    final photoUrl = await uploadAvatar(refreshedUser);
    final profile = <String, dynamic>{
      'displayName': displayName.text.trim(),
      'countryCode': countryCode,
      'birthDate': '${birthDate!.year.toString().padLeft(4,'0')}-${birthDate!.month.toString().padLeft(2,'0')}-${birthDate!.day.toString().padLeft(2,'0')}',
      'age': calculatedAge,
      if (photoUrl != null) 'photoUrl': photoUrl,
    };
    try {
      await InvitationService().completeRegistration(code, profile: profile);
    } on FirebaseFunctionsException catch (error) {
      if (code.trim().isNotEmpty ||
          !['unavailable', 'not-found'].contains(error.code)) {
        rethrow;
      }
      await _completeProfileWithoutCloudFunction(code, profile);
    }
  }

  Future<void> registerEmail() async {
    if (!validateProfileDetails()) return;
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

      await _completeRegistration(normalizedInviteCode);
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
    if (!validateProfileDetails()) return;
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
      await _completeRegistration(inviteCode.text);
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
    displayName.dispose();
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
                      profileFields(),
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
                      profileFields(),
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
