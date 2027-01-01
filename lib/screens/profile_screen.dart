import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'admin_screen.dart';
import 'login_screen.dart';
import 'wallet_screen.dart';
import 'daily_reward_screen.dart';
import 'agencies_screen.dart';

const Map<String, Map<String, String>> _profileCountryLabels = {
  'LB': {'name':'لبنان','flag':'🇱🇧'},
  'SY': {'name':'سوريا','flag':'🇸🇾'},
  'EG': {'name':'مصر','flag':'🇪🇬'},
  'IQ': {'name':'العراق','flag':'🇮🇶'},
  'PS': {'name':'فلسطين','flag':'🇵🇸'},
  'JO': {'name':'الأردن','flag':'🇯🇴'},
  'SA': {'name':'السعودية','flag':'🇸🇦'},
  'AE': {'name':'الإمارات','flag':'🇦🇪'},
  'KW': {'name':'الكويت','flag':'🇰🇼'},
  'QA': {'name':'قطر','flag':'🇶🇦'},
  'BH': {'name':'البحرين','flag':'🇧🇭'},
  'OM': {'name':'عُمان','flag':'🇴🇲'},
  'YE': {'name':'اليمن','flag':'🇾🇪'},
  'SD': {'name':'السودان','flag':'🇸🇩'},
  'LY': {'name':'ليبيا','flag':'🇱🇾'},
  'TN': {'name':'تونس','flag':'🇹🇳'},
  'DZ': {'name':'الجزائر','flag':'🇩🇿'},
  'MA': {'name':'المغرب','flag':'🇲🇦'},
  'MR': {'name':'موريتانيا','flag':'🇲🇷'},
  'SO': {'name':'الصومال','flag':'🇸🇴'},
  'DJ': {'name':'جيبوتي','flag':'🇩🇯'},
  'KM': {'name':'جزر القمر','flag':'🇰🇲'},
  'IN': {'name':'الهند','flag':'🇮🇳'},
  'PK': {'name':'باكستان','flag':'🇵🇰'},
  'BD': {'name':'بنغلاديش','flag':'🇧🇩'},
};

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
      'owner': 'مؤسس LAVORA',
      'superAdmin': 'سوبر أدمن',
      'deputyAdmin': 'نائب المدير العام',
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
      await FirebaseFirestore.instance.collection('publicProfiles').doc(user.uid)
          .set({'photoUrl': photoUrl, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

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

  Future<void> pickPopularImage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || uploadingAvatar) return;
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 85, maxWidth: 900,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw StateError('حجم الصورة يجب ألا يتجاوز 5 ميغابايت.');
      }
      final ext = image.name.toLowerCase().split('.').last;
      final type = ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg';
      setState(() => uploadingAvatar = true);
      final ref = FirebaseStorage.instance.ref()
          .child('users/${user.uid}/popular/popular.${type == 'image/png' ? 'png' : type == 'image/webp' ? 'webp' : 'jpg'}');
      await ref.putData(bytes, SettableMetadata(contentType: type));
      final url = await ref.getDownloadURL();
      await FirebaseFirestore.instance.collection('users').doc(user.uid)
          .update({'popularImageUrl': url});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث صورة الشائعة.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث صورة الشائعة: $error')));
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
      await FirebaseFirestore.instance.collection('publicProfiles').doc(uid).set({
        'displayName': result['displayName'],
        'photoUrl': (data['photoUrl'] ?? '').toString(),
        'countryCode': (data['countryCode'] ?? 'LB').toString(),
        'age': (data['age'] as num?)?.toInt() ?? 0,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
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
          final displayName = (data['displayName'] ?? user.displayName ?? 'عضو لافورا').toString();
          final username = (data['username'] ?? '@${user.uid.substring(0, user.uid.length > 8 ? 8 : user.uid.length)}').toString();
          final publicUid = (data['publicId'] ?? data['lavoraId'] ?? 'LAVORA-10000').toString();
          final followers = (data['followersCount'] ?? 0).toString();
          final fans = (data['fansCount'] ?? 0).toString();
          final charisma = (data['charisma'] ?? 0).toString();
          final photoUrl = (data['photoUrl'] ?? '').toString();
          final popularImageUrl = (data['popularImageUrl'] ?? '').toString();
          final role = (data['role'] ?? 'user').toString();
          final badges = Map<String, dynamic>.from(data['badges'] as Map? ?? {});
          final inviteCode = (data['inviteCode'] ?? 'غير متوفر').toString();
           final country = _profileCountryLabels[(data['countryCode'] ?? '').toString()];
           final age = (data['age'] as num?)?.toInt();
          final invitedCount = (data['invitedCount'] ?? 0).toString();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const _LatestAnnouncementsCard(),
              const SizedBox(height: 10),
              Card(
                color: const Color(0xFF173D30),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE7BD62),
                    child: Icon(Icons.calendar_month, color: Color(0xFF321720)),
                  ),
                  title: const Text('تسجيل الدخول اليومي',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  subtitle: const Text('ادخل يومياً واستلم 5,000 كوينز',
                      style: TextStyle(color: Color(0xFFE7D7B7))),
                  trailing: const Icon(Icons.chevron_left, color: Color(0xFFE7BD62)),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const DailyRewardPage()),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.task_alt, color: Color(0xFFE7BD62)),
                  title: const Text('المهام اليومية',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('تابع مهامك ومكافآتك اليومية'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MicDailyTaskPage()),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: InkWell(
                  onTap: uploadingAvatar ? null : pickAvatar,
                  customBorder: const CircleBorder(),
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFE7BD62), width: 3)),
                        child: CircleAvatar(
                        radius: 40,
                        backgroundColor: const Color(0xFF392616),
                        backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                        child: photoUrl.isEmpty
                            ? const Icon(Icons.person, size: 26, color: Colors.white)
                            : null,
                      )),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: const Color(0xFFE7BD62),
                          child: uploadingAvatar
                              ? const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.camera_alt, size: 17, color: Color(0xFF321720)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                InkWell(
                  onTap: pickPopularImage,
                  borderRadius: BorderRadius.circular(24),
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: const Color(0xFFE7BD62),
                    backgroundImage: popularImageUrl.isNotEmpty ? NetworkImage(popularImageUrl) : null,
                    child: popularImageUrl.isEmpty
                        ? const Icon(Icons.auto_awesome, size: 17, color: Color(0xFF321720))
                        : null,
                  ),
                ),
                const SizedBox(width: 9),
                Flexible(child: Text(displayName,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFE8B5)))),
                IconButton(
                  tooltip: 'تغيير صورة الشائعة',
                  onPressed: uploadingAvatar ? null : pickPopularImage,
                  icon: const Icon(Icons.edit, size: 17, color: Color(0xFFE7BD62)),
                ),
              ]),
              const SizedBox(height: 4),
               if (country != null || age != null)
                 Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                   if (country != null)
                     Chip(avatar: Text(country['flag']!, style: const TextStyle(fontSize: 17)),
                       label: Text('#${country['name']}')),
                   if (age != null && age >= 0)
                     Chip(avatar: const Icon(Icons.cake_outlined, size: 16),
                       label: Text('$age سنة')),
                 ]),
              Center(child: Text(username, style: const TextStyle(color: Color(0xFFD9C5A4)))),
              const SizedBox(height: 5),
              Center(child: Text('UID: $publicUid', style: const TextStyle(fontSize: 12, color: Color(0xFFE7BD62)))),
              const SizedBox(height: 5),
              Center(child: Text(roleName(role),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFE7BD62)))),
              const SizedBox(height: 12),
              Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 8, children: [
                if (role != 'user')
                  Chip(avatar: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 17),
                    backgroundColor: const Color(0xFF176B55),
                    label: Text(roleName(role), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                if (badges['vip'] == true)
                  const Chip(avatar: Icon(Icons.workspace_premium, color: Colors.white, size: 17),
                    backgroundColor: Color(0xFF23834A), label: Text('VIP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                if (badges['customerService'] == true)
                  const Chip(avatar: Icon(Icons.support_agent, color: Colors.white, size: 17),
                    backgroundColor: Color(0xFF315C9B), label: Text('خدمة العملاء', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                if (badges['featuredHost'] == true)
                  const Chip(avatar: Icon(Icons.mic, color: Colors.white, size: 17),
                    backgroundColor: Color(0xFF6B3B8E), label: Text('مضيف مميز', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                if (badges['celebrity'] == true)
                  const Chip(avatar: Icon(Icons.star, color: Colors.white, size: 17),
                    backgroundColor: Color(0xFF9A6A16), label: Text('شخصية مشهورة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
              ]),
              const SizedBox(height: 14),
              Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(children: [
                  Expanded(child: _ProfileStat(label: 'المتابعة', value: followers)),
                  Expanded(child: _ProfileStat(label: 'المعجبون', value: fans)),
                  Expanded(child: _ProfileStat(label: 'الكاريزما', value: charisma)),
                ]))),
              const SizedBox(height: 8),
              Card(child: ListTile(
                leading: const Icon(Icons.apartment, color: Color(0xFFE7BD62)),
                title: const Text('وكالتي', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('عرض وكالتي أو البحث عن وكالة والتقديم كمضيف'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AgenciesPage()),
                ),
              )),
              FilledButton.icon(onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WalletPage())),
                icon: const Icon(Icons.account_balance_wallet_outlined), label: const Text('المحفظة')),
              if (role == 'owner' || role == 'superAdmin' || role == 'admin') ...[
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF3B2B12),
                      child: Icon(Icons.admin_panel_settings, color: Color(0xFFE7BD62)),
                    ),
                    title: const Text('لوحة الإدارة والصلاحيات',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('إدارة الرتب وشارات فريق العمل'),
                    trailing: const Icon(Icons.chevron_left, color: Color(0xFFE7BD62)),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminPage()),
                    ),
                  ),
                ),
              ],
              if (role == 'customerService' || badges['customerService'] == true)
                const Center(child: Chip(label: Text('خدمة العملاء'))),
              const SizedBox(height: 18),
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
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: signOut,
                icon: const Icon(Icons.logout),
                label: const Text('تسجيل الخروج'),
              ),
              const SizedBox(height: 36),
            ],
          );
        },
      ),
    );
  }
}
class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFFE7BD62))),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFFD9C5A4))),
  ]);
}


class _LatestAnnouncementsCard extends StatelessWidget {
  const _LatestAnnouncementsCard();

  @override
  Widget build(BuildContext context) {
    final announcements = FirebaseFirestore.instance
        .collection('appAnnouncements')
        .where('published', isEqualTo: true)
        .orderBy('publishedAt', descending: true)
        .limit(5);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: announcements.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SizedBox.shrink();
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }
        final latest = snapshot.data!.docs.first.data();
        final title = (latest['title'] ?? 'تحديث جديد في لافورا').toString();
        final message = (latest['message'] ?? '').toString();
        final imageUrl = (latest['imageUrl'] ?? '').toString();
        return Card(
          color: const Color(0xFF173D30),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE7BD62), width: 1),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE7BD62),
              child: Icon(Icons.campaign_rounded, color: Color(0xFF173D30)),
            ),
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
            subtitle: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFE7D7B7)),
            ),
            trailing: const Icon(Icons.chevron_left, color: Color(0xFFE7BD62)),
            onTap: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: Text(title),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (imageUrl.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      if (imageUrl.isNotEmpty) const SizedBox(height: 12),
                      Text(message),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إغلاق'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
