import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final targetUid = TextEditingController();
  final announcementTitle = TextEditingController();
  final announcementMessage = TextEditingController();
  final announcementImageUrl = TextEditingController();
  String actorRole = 'user';
  String selectedRole = 'user';
  bool loading = true;
  bool savingRole = false;
  bool savingBadge = false;
  bool badgeEnabled = true;
  bool publishingAnnouncement = false;
  bool uploadingAnnouncementImage = false;

  static const Map<String, String> roleLabels = {
    'superAdmin': 'Super Admin',
    'deputyAdmin': 'نائب المدير العام',
    'admin': 'Admin',
    'bd': 'فريق BD',
    'customerService': 'خدمة العملاء',
    'manager': 'مدير مساعد',
    'user': 'مستخدم',
  };

  @override
  void initState() {
    super.initState();
    loadRole();
  }

  Future<void> loadRole() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw StateError('يجب تسجيل الدخول أولاً.');
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!snapshot.exists) throw StateError('ملف الحساب غير موجود.');
      final role = (snapshot.data()?['role'] ?? 'user').toString();
      if (!mounted) return;
      setState(() {
        actorRole = role;
        final roles = availableRoles(role);
        selectedRole = roles.isNotEmpty ? roles.first : 'user';
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر التحقق من الصلاحيات: $error')),
      );
    }
  }

  List<String> availableRoles(String role) {
    switch (role) {
      case 'owner':
        return roleLabels.keys.toList();
      case 'superAdmin':
        return ['admin', 'bd', 'customerService', 'manager', 'user'];
      case 'deputyAdmin':
        return ['bd', 'customerService', 'manager', 'user'];
      case 'admin':
        return ['bd', 'user'];
      default:
        return [];
    }
  }

  bool get canManage => availableRoles(actorRole).isNotEmpty;
  bool get canManageBadge => actorRole == 'owner' || actorRole == 'superAdmin';
  bool get canPublishAnnouncement => actorRole == 'owner' || actorRole == 'superAdmin';

  Future<void> pickAnnouncementImage() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw StateError('يجب تسجيل الدخول أولاً.');
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1400,
      );
      if (image == null) return;
      setState(() => uploadingAnnouncementImage = true);
      final bytes = await image.readAsBytes();
      final contentType = image.mimeType ?? 'image/jpeg';
      final extension = contentType == 'image/png' ? 'png' :
          contentType == 'image/webp' ? 'webp' : 'jpg';
      final ref = FirebaseStorage.instance.ref(
        'app-announcements/${user.uid}/${DateTime.now().millisecondsSinceEpoch}.$extension',
      );
      await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      final url = await ref.getDownloadURL();
      if (!mounted) return;
      announcementImageUrl.text = url;
      showMessage('تم رفع صورة الإعلان.');
    } catch (error) {
      showMessage('تعذر رفع صورة الإعلان: $error');
    } finally {
      if (mounted) setState(() => uploadingAnnouncementImage = false);
    }
  }

  Future<void> publishAnnouncement() async {
    final title = announcementTitle.text.trim();
    final message = announcementMessage.text.trim();
    final imageUrl = announcementImageUrl.text.trim();
    if (title.length < 3 || message.length < 5) {
      showMessage('اكتب عنواناً من 3 أحرف ونصاً من 5 أحرف على الأقل.');
      return;
    }
    setState(() => publishingAnnouncement = true);
    try {
      await FirebaseFirestore.instance.collection('appAnnouncements').add(
        <String, dynamic>{
          'title': title,
          'message': message,
          'imageUrl': imageUrl.isEmpty ? null : imageUrl,
          'published': true,
          'createdBy': FirebaseAuth.instance.currentUser!.uid,
          'publishedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
      announcementTitle.clear();
      announcementMessage.clear();
      announcementImageUrl.clear();
      showMessage('تم نشر إعلان التحديث وسيظهر للمستخدمين داخل التطبيق.');
    } on FirebaseFunctionsException catch (error) {
      showMessage(error.message ?? 'تعذر نشر الإعلان.');
    } catch (_) {
      showMessage('تعذر نشر الإعلان. تحقق من الاتصال وحاول مجدداً.');
    } finally {
      if (mounted) setState(() => publishingAnnouncement = false);
    }
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> changeRole() async {
    final uid = targetUid.text.trim();
    if (uid.isEmpty) {
      showMessage('أدخل معرّف المستخدم UID.');
      return;
    }
    setState(() => savingRole = true);
    try {
      await FirebaseFunctions.instance.httpsCallable('setUserRole').call(
        <String, dynamic>{'targetUid': uid, 'role': selectedRole},
      );
      showMessage('تم تحديث رتبة المستخدم وتسجيل العملية.');
    } on FirebaseFunctionsException catch (error) {
      showMessage(error.message ?? 'رفض الخادم تغيير الرتبة.');
    } catch (_) {
      showMessage('تعذر تنفيذ الترقية. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => savingRole = false);
    }
  }

  Future<void> changeBadge() async {
    final uid = targetUid.text.trim();
    if (uid.isEmpty) {
      showMessage('أدخل معرّف المستخدم UID أولاً.');
      return;
    }
    setState(() => savingBadge = true);
    try {
      await FirebaseFunctions.instance
          .httpsCallable('setCustomerServiceBadge')
          .call(<String, dynamic>{'targetUid': uid, 'enabled': badgeEnabled});
      showMessage(badgeEnabled
          ? 'تم إسناد شارة خدمة العملاء.'
          : 'تمت إزالة شارة خدمة العملاء.');
    } on FirebaseFunctionsException catch (error) {
      showMessage(error.message ?? 'رفض الخادم تعديل الشارة.');
    } catch (_) {
      showMessage('تعذر تعديل الشارة. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => savingBadge = false);
    }
  }

  @override
  void dispose() {
    targetUid.dispose();
    announcementTitle.dispose();
    announcementMessage.dispose();
    announcementImageUrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!canManage && !canManageBadge) {
      return Scaffold(
        appBar: AppBar(title: const Text('لوحة الإدارة')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('ليس لديك صلاحية الدخول إلى أدوات الإدارة.'),
          ),
        ),
      );
    }
    final roles = availableRoles(actorRole);
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة LAVORA')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.admin_panel_settings, color: Colors.amber),
              title: const Text('صلاحية حسابك'),
              subtitle: Text(actorRole == 'owner'
                  ? 'صاحب التطبيق'
                  : roleLabels[actorRole] ?? actorRole),
            ),
          ),
          const SizedBox(height: 16),
          const Text('إدارة المستخدمين',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: targetUid,
            decoration: const InputDecoration(
              labelText: 'معرّف المستخدم UID',
              hintText: 'أدخل UID للحساب المستهدف',
              border: OutlineInputBorder(),
            ),
          ),
          if (canManage) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: selectedRole,
              decoration: const InputDecoration(
                labelText: 'الرتبة الجديدة',
                border: OutlineInputBorder(),
              ),
              items: roles
                  .map((role) => DropdownMenuItem(
                        value: role,
                        child: Text(roleLabels[role] ?? role),
                      ))
                  .toList(),
              onChanged: savingRole
                  ? null
                  : (value) {
                      if (value != null) setState(() => selectedRole = value);
                    },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: savingRole ? null : changeRole,
              icon: const Icon(Icons.upgrade),
              label: Text(savingRole ? 'جارٍ التنفيذ...' : 'تحديث رتبة المستخدم'),
            ),
          ],
          if (canManageBadge) ...[
            const Divider(height: 32),
            const Text('شارة خدمة العملاء',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل الشارة'),
              subtitle: const Text('يمكن لصاحب التطبيق وSuper Admin فقط تعديلها.'),
              value: badgeEnabled,
              onChanged: savingBadge
                  ? null
                  : (value) => setState(() => badgeEnabled = value),
            ),
            FilledButton.tonalIcon(
              onPressed: savingBadge ? null : changeBadge,
              icon: const Icon(Icons.verified_user_outlined),
              label: Text(savingBadge ? 'جارٍ التنفيذ...' : 'حفظ حالة الشارة'),
            ),
          ],
          if (canPublishAnnouncement) ...[
            const Divider(height: 32),
            const Text('إعلان تحديث جديد للمستخدمين',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              'ينشر إعلاناً مباشراً داخل التطبيق ليظهر للمستخدمين عند فتح LAVORA. رابط الصورة اختياري.',
              textDirection: TextDirection.rtl,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: announcementTitle,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'عنوان الإعلان',
                border: OutlineInputBorder(),
              ),
            ),
            TextField(
              controller: announcementMessage,
              maxLength: 2000,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'تفاصيل التحديث',
                border: OutlineInputBorder(),
              ),
            ),
            TextField(
              controller: announcementImageUrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'رابط صورة الإعلان (اختياري)',
                hintText: 'https://...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: uploadingAnnouncementImage ? null : pickAnnouncementImage,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(uploadingAnnouncementImage
                  ? 'جارٍ رفع الصورة...'
                  : 'اختيار صورة الإعلان من الهاتف'),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: publishingAnnouncement ? null : publishAnnouncement,
              icon: const Icon(Icons.campaign_outlined),
              label: Text(publishingAnnouncement ? 'جارٍ النشر...' : 'نشر الإعلان لكل المستخدمين'),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'كل تغيير يُتحقق منه على الخادم ويُسجل في سجل الإدارة. لا تمنح هذه الشاشة صلاحيات من تلقاء نفسها.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
