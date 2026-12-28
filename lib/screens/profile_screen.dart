import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'login_screen.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool saving = false;
  bool uploadingAvatar = false;

  String roleName(String role) {
    const names = {
      'owner': 'مالك التطبيق',
      'superAdmin': 'Super Admin',
      'admin': 'Admin',
      'bd': 'فريق BD',
      'customerService': 'خدمة العملاء',
      'manager': 'مدير مساعد',
      'user': 'مستخدم',
    };
    return names[role] ?? 'مستخدم';
  }

  Future<void> pickAvatar() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || uploadingAvatar) return;

    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (image == null) return;

      final bytes = await image.readAsBytes();
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw StateError('حجم الصورة يجب ألا يتجاوز 5 ميغابايت.');
      }

      final extension = image.name.toLowerCase().split('.').last;
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      setState(() => uploadingAvatar = true);
      final reference = FirebaseStorage.instance
          .ref()
          .child('users/${user.uid}/avatar/profile.${contentType == 'image/png' ? 'png' : contentType == 'image/webp' ? 'webp' : 'jpg'}');
      await reference.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      final photoUrl = await reference.getDownloadURL();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'photoUrl': photoUrl});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الصورة الشخصية.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر رفع الصورة: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  Future<void> editProfile(Map<String, dynamic> data) async {
    final name = TextEditingController(text: (data['displayName'] ?? '').toString());
    final bio = TextEditingController(text: (data['bio'] ?? '').toString());
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تعديل الملف الشخصي'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 40,
              decoration: const InputDecoration(labelText: 'الاسم الظاهر')),
            const SizedBox(height: 10),
            TextField(controller: bio, maxLength: 160, maxLines: 3,
              decoration: const InputDecoration(labelText: 'نبذة عنك')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, {
            'displayName': name.text.trim(),
            'bio': bio.text.trim(),
          }), child: const Text('حفظ')),
        ],
      ),
    );
    name.dispose();
    bio.dispose();
    if (result == null) return;
    if (result['displayName']!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب اسماً ظاهراً أولاً.')));
      return;
    }
    setState(() => saving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await FirebaseFirestore.instance.collection('users').doc(uid).update(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الملف الشخصي.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ التعديلات. حاول مرة أخرى.')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen(firebaseReady: true)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('يرجى تسجيل الدخول أولاً.')));
    }
    final profile = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return Scaffold(
      appBar: AppBar(title: const Text('ملفي الشخصي - LAVORA')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: profile.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذر تحميل الملف الشخصي.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!.data();
          if (data == null) {
            return const Center(child: Text('لم يتم إنشاء ملف لهذا الحساب بعد.'));
          }
          final displayName = (data['displayName'] ?? 'عضو LAVORA').toString();
          final photoUrl = (data['photoUrl'] ?? '').toString();
          final role = (data['role'] ?? 'user').toString();
          final badges = Map<String, dynamic>.from(data['badges'] as Map? ?? {});
          final inviteCode = (data['inviteCode'] ?? 'غير متوفر').toString();
          final invitedCount = (data['invitedCount'] ?? 0).toString();
          final contact = (data['email'] ?? data['phoneNumber'] ?? user.email ?? 'غير متوفر').toString();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Center(
                child: InkWell(
                  onTap: uploadingAvatar ? null : pickAvatar,
                  customBorder: const CircleBorder(),
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: Colors.deepPurple.shade300,
                        backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                        child: photoUrl.isEmpty
                            ? const Icon(Icons.person, size: 52, color: Colors.white)
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Colors.deepPurple,
                          child: uploadingAvatar
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.camera_alt, size: 17, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(child: Text(displayName,
                style: Theme.of(context).textTheme.headlineSmall)),
              const SizedBox(height: 6),
              Center(child: Chip(label: Text(roleName(role)))),
              if (role == 'customerService' || badges['customerService'] == true)
                const Center(child: Chip(label: Text('خدمة العملاء'))),
              const SizedBox(height: 18),
              Card(child: ListTile(
                leading: const Icon(Icons.alternate_email),
                title: const Text('وسيلة التواصل'),
                subtitle: Text(contact),
              )),
              Card(child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('نبذة'),
                subtitle: Text((data['bio'] ?? 'أضف نبذة قصيرة عنك').toString()),
              )),
              Card(child: ListTile(
                leading: const Icon(Icons.card_giftcard),
                title: const Text('رمز الدعوة'),
                subtitle: SelectableText(inviteCode),
              )),
              Card(child: ListTile(
                leading: const Icon(Icons.group_outlined),
                title: const Text('الأصدقاء المدعوون'),
                trailing: Text(invitedCount),
              )),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: saving ? null : () => editProfile(data),
                icon: const Icon(Icons.edit_outlined),
                label: Text(saving ? 'جارٍ الحفظ...' : 'تعديل الملف الشخصي'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: signOut,
                icon: const Icon(Icons.logout),
                label: const Text('تسجيل الخروج'),
              ),
            ],
          );
        },
      ),
    );
  }
}
