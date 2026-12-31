import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../widgets/room_poll_panel.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:uuid/uuid.dart';
import 'package:permission_handler/permission_handler.dart';


const List<Map<String, String>> _roomCountries = [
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
Map<String, String> _roomCountry(String code) => _roomCountries.firstWhere((c) => c['code'] == code, orElse: () => _roomCountries.first);

class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  bool creating = false;
  String selectedTab = 'rooms';
  String searchText = '';
  final FocusNode searchFocus = FocusNode();
  Set<String> followingHostUids = {};

  @override
  void initState() { super.initState(); _loadFollowing(); }

  @override
  void dispose() { searchFocus.dispose(); super.dispose(); }

  Future<void> _loadFollowing() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snapshot = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final data = snapshot.data() ?? {};
      final raw = data['followingUids'] ?? data['followingIds'] ?? data['following'];
      if (!mounted || raw is! List) return;
      setState(() => followingHostUids = raw.map((value) => value.toString()).toSet());
    } catch (_) {}
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<String> _uploadRoomAsset(XFile image, String folder) async {
    final bytes = await image.readAsBytes();
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
      throw StateError('حجم الصورة يجب ألا يتجاوز 8 ميغابايت.');
    }
    final extension = image.name.toLowerCase().split('.').last;
    final safeExtension = ['png', 'webp'].contains(extension) ? extension : 'jpg';
    final contentType = safeExtension == 'png'
        ? 'image/png'
        : safeExtension == 'webp'
            ? 'image/webp'
            : 'image/jpeg';
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('سجّل الدخول أولاً.');
    final storageRef = FirebaseStorage.instance.ref().child(
      '$folder/$uid/${const Uuid().v4()}.$safeExtension',
    );
    await storageRef.putData(bytes, SettableMetadata(contentType: contentType));
    return storageRef.getDownloadURL();
  }

  Future<void> toggleFollowHost(String hostUid) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) { message('سجّل الدخول لمتابعة المضيفين.'); return; }
    if (currentUid == hostUid) { message('لا يمكنك متابعة حسابك.'); return; }
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('toggleFollowUser')
          .call({'targetUid': hostUid});
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        if (data['following'] == true) {
          followingHostUids.add(hostUid);
        } else {
          followingHostUids.remove(hostUid);
        }
      });
      message(data['following'] == true ? 'أصبحت تتابع المضيف.' : 'تم إلغاء المتابعة.');
    } on FirebaseFunctionsException catch (e) {
      message(e.message ?? 'تعذرت متابعة المضيف.');
    } catch (_) {
      message('تعذر الاتصال بالخادم.');
    }
  }

  Future<void> createRoom() async {
    final controller = TextEditingController();
    var micCapacity = 20;
    var countryCode = 'LB';
    XFile? backgroundImage;
    XFile? popularImage;
    final settings = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('إنشاء غرفة صوتية'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: controller, autofocus: true, maxLength: 60,
              decoration: const InputDecoration(labelText: 'اسم الغرفة')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: countryCode,
              decoration: const InputDecoration(labelText: 'بلد الغرفة / علم الدولة'),
              items: _roomCountries.map((c) => DropdownMenuItem(value: c['code'], child: Text('${c['flag']}  #${c['name']}'))).toList(),
              onChanged: (value) { if (value != null) setDialogState(() => countryCode = value); },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: micCapacity,
              decoration: const InputDecoration(labelText: 'عدد مقاعد الميكروفون'),
              items: List<int>.generate(60, (index) => index + 1)
                  .map((value) => DropdownMenuItem(value: value, child: Text('$value مقعد')))
                  .toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => micCapacity = value);
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await ImagePicker().pickImage(
                  source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600,
                );
                if (picked != null) setDialogState(() => backgroundImage = picked);
              },
              icon: const Icon(Icons.wallpaper),
              label: Text(backgroundImage == null ? 'اختيار خلفية من المعرض' : 'تم اختيار الخلفية'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await ImagePicker().pickImage(
                  source: ImageSource.gallery, imageQuality: 85, maxWidth: 1200,
                );
                if (picked != null) setDialogState(() => popularImage = picked);
              },
              icon: const Icon(Icons.star_rounded),
              label: Text(popularImage == null
                  ? 'اختيار صورة الشائعة'
                  : 'تم اختيار صورة الشائعة'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {
              'title': controller.text.trim(),
              'micCapacity': micCapacity,
              'countryCode': countryCode,
              'backgroundImage': backgroundImage,
              'popularImage': popularImage,
            }), child: const Text('إنشاء')),
          ],
        ),
      ),
    );
    controller.dispose();
    if (settings == null) return;
    final title = (settings['title'] ?? '').toString();
    if (title.length < 2) return;
    setState(() => creating = true);
    try {
      String? backgroundUrl;
      String? popularImageUrl;
      if (backgroundImage != null) {
        final bytes = await backgroundImage!.readAsBytes();
        if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
          throw StateError('حجم خلفية الغرفة يجب ألا يتجاوز 8 ميغابايت.');
        }
        final extension = backgroundImage!.name.toLowerCase().split('.').last;
        final contentType = extension == 'png' ? 'image/png' : extension == 'webp' ? 'image/webp' : 'image/jpeg';
        final storageRef = FirebaseStorage.instance.ref()
            .child('room-backgrounds/${FirebaseAuth.instance.currentUser!.uid}/${const Uuid().v4()}');
        await storageRef.putData(bytes, SettableMetadata(contentType: contentType));
        backgroundUrl = await storageRef.getDownloadURL();
      }
      final selectedPopularImage = settings['popularImage'] as XFile?;
      if (selectedPopularImage != null) {
        popularImageUrl = await _uploadRoomAsset(selectedPopularImage, 'room-popular-images');
      }
      final result = await FirebaseFunctions.instance.httpsCallable('createRoom')
          .call(<String, dynamic>{
            'title': title.trim(),
            'micCapacity': settings['micCapacity'],
            'countryCode': settings['countryCode'],
            if (backgroundUrl != null) 'imageUrl': backgroundUrl,
            if (popularImageUrl != null) 'popularImageUrl': popularImageUrl,
          });
      final data = Map<String, dynamic>.from(result.data as Map);
      if (data['roomId'] is! String) throw StateError('Missing room ID');
      final hostUid = FirebaseAuth.instance.currentUser?.uid;
      if (hostUid != null) {
        await joinRoom(data['roomId'] as String, title.trim(), hostUid, imageUrl: backgroundUrl ?? '');
      } else {
        message('تم إنشاء الغرفة. سجّل الدخول للدخول إليها.');
      }
    } on FirebaseFunctionsException catch (e) {
      message(e.message ?? 'تعذر إنشاء الغرفة.');
    } catch (_) {
      message('تعذر إنشاء الغرفة. تحقق من اتصال الخادم.');
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  Future<void> joinRoom(String roomId, String title, String hostUid, {String imageUrl = ''}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { message('سجّل الدخول أولاً.'); return; }
    Room? liveRoom;
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('createRoomToken')
          .call(<String, dynamic>{'roomId': roomId});
      final data = Map<String, dynamic>.from(result.data as Map);
      final serverUrl = data['serverUrl'] as String?;
      final token = data['token'] as String?;
      final canPublish = data['canPublish'] == true;
      if (serverUrl == null || token == null) throw StateError('Missing LiveKit credentials');
      liveRoom = Room();
      await liveRoom.connect(serverUrl, token);
      if (!mounted) { await liveRoom.disconnect(); return; }
      await Navigator.push(context, MaterialPageRoute(builder: (_) => _LiveRoomPage(
        room: liveRoom!, roomId: roomId, title: title, isHost: hostUid == user.uid,
        canPublish: canPublish, imageUrl: imageUrl,
        onClose: hostUid == user.uid ? () => closeRoom(roomId) : null,
      )));
    } on FirebaseFunctionsException catch (e) {
      if (liveRoom != null) await liveRoom.disconnect();
      message(e.message ?? 'تعذر دخول الغرفة.');
    } catch (_) {
      if (liveRoom != null) await liveRoom.disconnect();
      message('تعذر الاتصال الصوتي. تحقق من إعداد LiveKit والإنترنت.');
    }
  }

  Future<void> closeRoom(String roomId) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('closeRoom')
          .call(<String, dynamic>{'roomId': roomId});
      message('تم إغلاق الغرفة.');
    } on FirebaseFunctionsException catch (e) {
      message(e.message ?? 'تعذر إغلاق الغرفة.');
    }
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filteredRooms(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> rooms) {
    final query = searchText;
    return rooms.where((doc) {
      final data = doc.data();
      final hostUid = (data['hostUid'] ?? '').toString();
      final popular = data['isPopular'] == true || data['popular'] == true;
      if (selectedTab == 'following' && !followingHostUids.contains(hostUid)) return false;
      if (selectedTab == 'popular' && !popular) return false;
      if (query.isEmpty) return true;
      final title = (data['title'] ?? '').toString().toLowerCase();
      final host = (data['hostName'] ?? '').toString().toLowerCase();
      return title.contains(query) || host.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('LAVORA • لافورا', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
      centerTitle: true,
      actions: [
        IconButton(tooltip: 'بحث', onPressed: () => searchFocus.requestFocus(),
          icon: const Icon(Icons.search)),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      backgroundColor: const Color(0xFFE7BD62),
      foregroundColor: const Color(0xFF082C28),
      onPressed: creating ? null : createRoom,
      icon: const Icon(Icons.add),
      label: Text(creating ? 'يرجى الانتظار' : 'إنشاء غرفة'),
    ),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('rooms')
          .where('status', isEqualTo: 'open')
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        final rooms = snapshot.data?.docs ?? [];
        return ListView(
          padding: const EdgeInsets.fromLTRB(13, 7, 13, 96),
          children: [
            Row(children: [
              _RoomTab(label: 'متابعة', selected: selectedTab == 'following',
                onTap: () => setState(() => selectedTab = 'following')),
              const SizedBox(width: 8),
              _RoomTab(label: 'غرف', selected: selectedTab == 'rooms',
                onTap: () => setState(() => selectedTab = 'rooms')),
              const SizedBox(width: 8),
              _RoomTab(label: 'شائعة', selected: selectedTab == 'popular',
                onTap: () => setState(() => selectedTab = 'popular')),
            ]),
            const SizedBox(height: 8),
            TextField(
              focusNode: searchFocus,
              onChanged: (value) => setState(() => searchText = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'ابحث عن غرفة أو مضيف', prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: const Color(0xFFFFD987), width: 1.1),
                gradient: const LinearGradient(
                  begin: Alignment.topRight, end: Alignment.bottomLeft,
                  colors: [Color(0xFF9A6A23), Color(0xFF145044), Color(0xFF061D1B)],
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.stars_rounded, color: Color(0xFFFFE7A8), size: 26),
                  SizedBox(width: 8),
                  Text('LAVORA • WEEKLY STAR', style: TextStyle(color: Color(0xFFFFE7A8),
                    fontWeight: FontWeight.w900, letterSpacing: 1.1, fontSize: 14)),
                ]),
                const SizedBox(height: 12),
                const Text('نجوم لافورا الأسبوعية', style: TextStyle(fontSize: 20,
                  color: Colors.white, fontWeight: FontWeight.w900)),
                const SizedBox(height: 7),
                const Text('فعاليات وتحديات وغرف مميزة بانتظارك',
                  style: TextStyle(color: Color(0xFFFFEBD0), height: 1.4)),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFD987),
                    foregroundColor: const Color(0xFF0C3F37)),
                  onPressed: () => message('سيتم عرض الفعاليات عند تفعيل نظامها.'),
                  child: const Text('اكتشف الفعالية'),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: const [
              Expanded(child: _RoomShortcut(icon: Icons.auto_awesome, title: 'الكاريزما')),
              SizedBox(width: 9),
              Expanded(child: _RoomShortcut(icon: Icons.favorite, title: 'قائمة CP')),
              SizedBox(width: 9),
              Expanded(child: _RoomShortcut(icon: Icons.groups, title: 'عائلة')),
            ]),
            const SizedBox(height: 16),
            const Text('الغرف المباشرة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (snapshot.hasError)
              const Center(child: Padding(padding: EdgeInsets.all(24),
                child: Text('تعذر تحميل الغرف. تحقق من اتصال Firebase وقواعد Firestore.')))
            else if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (rooms.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(24), child: Column(children: [
                Icon(Icons.headphones, size: 32, color: Color(0xFFE7BD62)),
                SizedBox(height: 12),
                Text('لا توجد غرف مباشرة الآن'),
                SizedBox(height: 5),
                Text('أنشئ أول غرفة صوتية وابدأ اللقاء.', textAlign: TextAlign.center),
              ])))
            else if (_filteredRooms(rooms).isEmpty)
              Card(child: Padding(padding: const EdgeInsets.all(22), child: Column(children: [
                const Icon(Icons.headphones, size: 30, color: Color(0xFFE7BD62)),
                const SizedBox(height: 9),
                Text(selectedTab == 'following'
                    ? 'لا توجد غرف من الحسابات التي تتابعها'
                    : selectedTab == 'popular' ? 'لا توجد غرف شائعة حالياً' : 'لا توجد نتائج مطابقة'),
              ])))
            else
              ..._filteredRooms(rooms).map((doc) {
                final data = doc.data();
                final title = (data['title'] ?? 'غرفة LAVORA').toString();
                final hostUid = (data['hostUid'] ?? '').toString();
                final hostName = (data['hostName'] ?? 'مضيف LAVORA').toString();
                final category = (data['category'] ?? 'عام').toString();
                final count = data['memberCount'] ?? data['participantsCount'];
                final imageUrl = (data['imageUrl'] ?? '').toString();
                final hostPhotoUrl = (data['hostPhotoUrl'] ?? '').toString();
                final isPopular = data['isPopular'] == true || data['popular'] == true;
                final roomCountry = _roomCountry((data['countryCode'] ?? 'LB').toString());
                return Card(
                  clipBehavior: Clip.antiAlias,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () => joinRoom(doc.id, title, hostUid, imageUrl: imageUrl),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(height: 88, width: double.infinity,
                        child: Stack(fit: StackFit.expand, children: [
                          if (imageUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              memCacheWidth: 480,
                              maxWidthDiskCache: 640,
                              placeholder: (_, __) => const _RoomArtwork(),
                              errorWidget: (_, __, ___) => const _RoomArtwork(),
                            )
                          else
                            const _RoomArtwork(),
                          if (isPopular)
                            Positioned(top: 7, left: 7,
                              child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(color: const Color(0xFFE7BD62), borderRadius: BorderRadius.circular(18)),
                                child: const Text('شائعة', style: TextStyle(color: Color(0xFF082C28), fontWeight: FontWeight.w900, fontSize: 11)))),
                          Positioned(top: 7, right: 7,
                            child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(color: const Color(0xFFE7BD62),
                                borderRadius: BorderRadius.circular(20)),
                              child: Text(count is num ? '$count شخص' : 'مباشر',
                                style: const TextStyle(color: Color(0xFF082C28), fontWeight: FontWeight.bold))),
                          ),
                          Positioned(bottom: 7, right: 8,
                            child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(color: Colors.black.withOpacity(.55),
                                borderRadius: BorderRadius.circular(16)),
                              child: Text(category, style: const TextStyle(color: Colors.white))),
                          ),
                        ]),
                      ),
                      Padding(padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
                        child: Row(children: [
                          CircleAvatar(radius: 14, backgroundColor: const Color(0xFF176B55),
                            backgroundImage: hostPhotoUrl.isNotEmpty
                                ? CachedNetworkImageProvider(hostPhotoUrl, maxWidth: 96, maxHeight: 96)
                                : null,
                            child: hostPhotoUrl.isEmpty ? const Icon(Icons.person, color: Color(0xFFE7BD62), size: 19) : null),
                          const SizedBox(width: 9),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 3),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Flexible(child: Text('المضيف: $hostName', maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: Color(0xFFF1D58A)))),
                              const SizedBox(width: 7),
                              Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: const Color(0x2228A89A), borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0x8874C9B6))),
                                child: Text('${roomCountry['flag']}  #${roomCountry['name']}',
                                  style: const TextStyle(fontSize: 10, color: Color(0xFFFFE7A8), fontWeight: FontWeight.w700))),
                            ]),
                          ])),
                          if (hostUid != FirebaseAuth.instance.currentUser?.uid)
                            IconButton(
                              tooltip: followingHostUids.contains(hostUid) ? 'إلغاء المتابعة' : 'متابعة المضيف',
                              onPressed: () => toggleFollowHost(hostUid),
                              icon: Icon(
                                followingHostUids.contains(hostUid) ? Icons.person_remove_alt_1 : Icons.person_add_alt_1,
                                color: const Color(0xFFE7BD62),
                              ),
                            ),
                          const Icon(Icons.arrow_forward_ios, size: 15, color: Color(0xFFE7BD62)),
                        ]),
                      ),
                    ]),
                  ),
                );
              }),
          ],
        );
      },
    ),
  );
}

class _RoomTab extends StatelessWidget {
  const _RoomTab({required this.label, required this.selected, required this.onTap});
  final String label; final bool selected; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(child: InkWell(
    borderRadius: BorderRadius.circular(18), onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFE7BD62) : const Color(0xFF0B443B),
        borderRadius: BorderRadius.circular(18)),
      alignment: Alignment.center,
      child: Text(label, style: TextStyle(
        color: selected ? const Color(0xFF082C28) : const Color(0xFFFFEBD0),
        fontWeight: FontWeight.w900)),
    ),
  ));
}

class _RoomShortcut extends StatelessWidget {
  const _RoomShortcut({required this.icon, required this.title});
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
    decoration: BoxDecoration(color: const Color(0xFF0C5147),
      borderRadius: BorderRadius.circular(17)),
    child: Column(children: [
      Icon(icon, color: const Color(0xFFF0C65B), size: 23),
      const SizedBox(height: 6),
      Text(title, style: const TextStyle(color: Color(0xFFFFF4DC),
        fontSize: 11, fontWeight: FontWeight.w800)),
    ]),
  );
}

class _RoomArtwork extends StatelessWidget {
  const _RoomArtwork();
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft,
      colors: [Color(0xFF176B55), Color(0xFF103B32), Color(0xFF080D12)],
    )),
    child: const Center(child: Icon(Icons.graphic_eq, size: 30, color: Color(0xFFE7BD62))),
  );
}

class _LiveRoomPage extends StatefulWidget {
  const _LiveRoomPage({required this.room, required this.roomId, required this.title, required this.isHost,
    required this.canPublish, required this.onClose, this.imageUrl = ''});
  final Room room;
  final String roomId;
  final String title;
  final bool isHost;
  final bool canPublish;
  final String imageUrl;
  final Future<void> Function()? onClose;
  @override
  State<_LiveRoomPage> createState() => _LiveRoomPageState();
}

class _LiveRoomPageState extends State<_LiveRoomPage> {
  bool microphoneOn = false;
  bool leaving = false;
  bool minimized = false;
  int micRewardSeconds = 0;
  bool micRewardClaimed = false;
  Timer? micRewardHeartbeat;
  bool micRewardSessionStarted = false;
  late String displayTitle;
  late String roomBackgroundUrl;
  String popularImageUrl = '';
  AudioPlayer? roomMusicPlayer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? roomSettingsSubscription;
  String selectedSongName = '';
  String currentSharedMusicUrl = '';
  bool allowEntranceEffects = true;
  bool allowGiftEffects = true;
  @override
  void initState() {
    super.initState();
    displayTitle = widget.title;
    roomBackgroundUrl = widget.imageUrl;
    roomSettingsSubscription = FirebaseFirestore.instance
        .collection('rooms').doc(widget.roomId).snapshots().listen((snapshot) {
      final data = snapshot.data();
      if (data == null || !mounted) return;
      final nextBackground = (data['imageUrl'] ?? '').toString();
      final nextTitle = (data['title'] ?? displayTitle).toString();
      final nextPopular = (data['popularImageUrl'] ?? data['hostPhotoUrl'] ?? '').toString();
      final nextEntranceEffects = data['allowEntranceEffects'] != false;
      final nextGiftEffects = data['allowGiftEffects'] != false;
      final nextSongUrl = (data['sharedSongUrl'] ?? '').toString();
      selectedSongName = (data['sharedSongName'] ?? '').toString();
      if (nextBackground != roomBackgroundUrl || nextTitle != displayTitle ||
          nextPopular != popularImageUrl ||
          nextEntranceEffects != allowEntranceEffects ||
          nextGiftEffects != allowGiftEffects) {
        setState(() {
          roomBackgroundUrl = nextBackground;
          displayTitle = nextTitle;
          popularImageUrl = nextPopular;
          allowEntranceEffects = nextEntranceEffects;
          allowGiftEffects = nextGiftEffects;
        });
      }
      if (nextSongUrl != currentSharedMusicUrl) {
        unawaited(_syncSharedMusic(nextSongUrl));
      }
    });
    if (widget.isHost) {
      _refreshMicRewardStatus();
      _loadPopularImage();
    }
  }

  Future<void> _syncSharedMusic(String url) async {
    if (url == currentSharedMusicUrl) return;
    currentSharedMusicUrl = url;
    final player = roomMusicPlayer ??= AudioPlayer();
    try {
      if (url.isEmpty) {
        await player.stop();
        if (mounted) setState(() => selectedSongName = '');
      } else {
        await player.setUrl(url);
        await player.play();
      }
    } catch (error) {
      debugPrint('LAVORA shared room music error: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تشغيل صوت الغرفة المشترك على هذا الجهاز.')),
        );
      }
    }
  }

  Future<void> _loadPopularImage() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final url = (snap.data()?['popularImageUrl'] ?? '').toString();
      if (mounted) setState(() => popularImageUrl = url);
    } catch (_) {}
  }

  Future<String> _uploadRoomAsset(XFile image, String folder) async {
    final bytes = await image.readAsBytes();
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
      throw StateError('حجم الصورة يجب ألا يتجاوز 8 ميغابايت.');
    }
    final extension = image.name.toLowerCase().split('.').last;
    final contentType = extension == 'png' ? 'image/png' : extension == 'webp' ? 'image/webp' : 'image/jpeg';
    final fileExtension = contentType == 'image/png' ? 'png' : contentType == 'image/webp' ? 'webp' : 'jpg';
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final reference = FirebaseStorage.instance.ref()
        .child('$folder/$uid/${Uuid().v4()}.$fileExtension');
    await reference.putData(bytes, SettableMetadata(contentType: contentType));
    return reference.getDownloadURL();
  }

  Future<void> _openRoomSettings() async {
    if (!widget.isHost) return;
    final nameController = TextEditingController(text: displayTitle);
    final moderatorController = TextEditingController();
    XFile? selectedBackground;
    XFile? selectedPopularImage;
    var roomLevel = 1;
    var countryCode = 'LB';
    try {
      final current = await FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).get();
      final data = current.data() ?? {};
      moderatorController.text = (data['moderatorUid'] ?? '').toString();
      roomLevel = ((data['roomLevel'] as num?) ?? 1).toInt().clamp(1, 100);
      countryCode = _roomCountry((data['countryCode'] ?? 'LB').toString())['code']!;
      allowEntranceEffects = data['allowEntranceEffects'] != false;
      allowGiftEffects = data['allowGiftEffects'] != false;
    } catch (_) {}
    if (!mounted) { nameController.dispose(); moderatorController.dispose(); return; }
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFFFFD987), width: 1.4),
              gradient: const LinearGradient(
                begin: Alignment.topRight, end: Alignment.bottomLeft,
                colors: [Color(0xFF145044), Color(0xFF102F2D), Color(0xFF080D12)],
              ),
              boxShadow: [BoxShadow(color: const Color(0xFFE7BD62).withOpacity(.22), blurRadius: 24)],
            ),
            child: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFFFFD987), size: 34),
                const SizedBox(height: 8),
                const Text('إعدادات غرفة LAVORA', textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFFFE7A8), fontSize: 19, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                const Text('لوحة خاصة بمالك الغرفة — لا تظهر للمستمعين', textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 18),
                TextField(controller: nameController, maxLength: 60,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'اسم الغرفة', labelStyle: TextStyle(color: Color(0xFFFFD987)),
                    prefixIcon: Icon(Icons.edit, color: Color(0xFFFFD987)),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0x66FFD987))),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFFFD987))),
                  )),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: countryCode, dropdownColor: const Color(0xFF18322F),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'بلد الغرفة / علم الدولة',
                    labelStyle: TextStyle(color: Color(0xFFFFD987)),
                    prefixIcon: Icon(Icons.flag_rounded, color: Color(0xFFFFD987))),
                  items: _roomCountries.map((c) => DropdownMenuItem(value: c['code'], child: Text('${c['flag']}  #${c['name']}'))).toList(),
                  onChanged: (value) { if (value != null) setDialogState(() => countryCode = value); },
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0x33202020),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x99FFD987)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Row(children: [
                      Icon(Icons.dashboard_customize, color: Color(0xFFFFD987), size: 19),
                      SizedBox(width: 7),
                      Text('صندوق أدوات الغرفة', style: TextStyle(
                        color: Color(0xFFFFE7A8), fontWeight: FontWeight.w900)),
                    ]),
                    const SizedBox(height: 9),
                    _roomImagePickerTile(
                      icon: Icons.wallpaper_rounded,
                      title: 'إضافة خلفية الغرفة',
                      subtitle: selectedBackground == null ? 'اختيار صورة من الهاتف' : 'تم اختيار خلفية جديدة',
                      onTap: () async {
                        final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1400);
                        if (image != null) setDialogState(() => selectedBackground = image);
                      },
                    ),
                    const SizedBox(height: 8),
                    _roomImagePickerTile(
                      icon: Icons.stars_rounded,
                      title: 'إضافة صورة الشائعة',
                      subtitle: selectedPopularImage == null ? 'اختيار صورة الشائعة من الهاتف' : 'تم اختيار صورة الشائعة',
                      onTap: () async {
                        final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 900);
                        if (image != null) setDialogState(() => selectedPopularImage = image);
                      },
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () async {
                        try {
                          final picked = await FilePicker.platform.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg'],
                            withData: true,
                          );
                          if (picked == null || picked.files.isEmpty) return;
                          final file = picked.files.single;
                          final bytes = file.bytes;
                          if (bytes == null || bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
                            throw StateError('تعذر قراءة الأغنية أو أن حجمها يتجاوز 15 ميغابايت.');
                          }
                          final ext = (file.extension ?? 'mp3').toLowerCase();
                          final mime = ext == 'wav' ? 'audio/wav' : ext == 'ogg' ? 'audio/ogg' : ext == 'm4a' ? 'audio/mp4' : ext == 'aac' ? 'audio/aac' : 'audio/mpeg';
                          final storageRef = FirebaseStorage.instance.ref()
                              .child('room-music/${widget.roomId}/${Uuid().v4()}.$ext');
                          await storageRef.putData(bytes, SettableMetadata(contentType: mime));
                          final songUrl = await storageRef.getDownloadURL();
                          await FirebaseFunctions.instance.httpsCallable('setRoomMusic').call({
                            'roomId': widget.roomId,
                            'songUrl': songUrl,
                            'songName': file.name,
                          });
                          selectedSongName = file.name;
                          await _syncSharedMusic(songUrl);
                          setDialogState(() {});
                        } catch (e) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تعذر تشغيل الأغنية: $e')));
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          color: Colors.white.withOpacity(.06),
                          border: Border.all(color: const Color(0x88FFD987)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.library_music, color: Color(0xFFFFD987), size: 25),
                          const SizedBox(width: 10),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('إضافة أغاني من الهاتف', style: TextStyle(
                              color: Color(0xFFFFE7A8), fontWeight: FontWeight.bold)),
                            Text(selectedSongName.isEmpty ? 'اختيار ملف صوتي وتشغيله على جهازك' : selectedSongName,
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ])),
                          const Icon(Icons.add_circle_outline, color: Color(0xFFFFD987)),
                        ]),
                      ),
                    ),
                    if (selectedSongName.isNotEmpty) Row(children: [
                      IconButton(
                        tooltip: 'إيقاف الأغنية للجميع',
                        onPressed: () async {
                          try {
                            await FirebaseFunctions.instance.httpsCallable('setRoomMusic').call({
                              'roomId': widget.roomId,
                              'songUrl': '',
                              'songName': '',
                            });
                            await _syncSharedMusic('');
                            setDialogState(() {});
                          } catch (error) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تعذر إيقاف الأغنية المشتركة.')));
                          }
                        },
                        icon: const Icon(Icons.stop_circle, color: Colors.white70, size: 23),
                      ),
                      const Expanded(child: Text('الأغنية مشتركة وتُشغّل لكل الموجودين بالغرفة',
                        style: TextStyle(color: Colors.white70, fontSize: 10))),
                    ]),
                    const Divider(color: Color(0x55FFD987), height: 18),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: allowEntranceEffects,
                      activeColor: const Color(0xFFFFD987),
                      title: const Text('تأثيرات الدخول', style: TextStyle(color: Colors.white, fontSize: 13)),
                      subtitle: const Text('السماح بتأثيرات دخول الأعضاء', style: TextStyle(color: Colors.white60, fontSize: 10)),
                      onChanged: (value) => setDialogState(() => allowEntranceEffects = value),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: allowGiftEffects,
                      activeColor: const Color(0xFFFFD987),
                      title: const Text('تأثيرات الهدايا', style: TextStyle(color: Colors.white, fontSize: 13)),
                      subtitle: const Text('السماح بعرض تأثيرات الهدايا', style: TextStyle(color: Colors.white60, fontSize: 10)),
                      onChanged: (value) => setDialogState(() => allowGiftEffects = value),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                TextField(controller: moderatorController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'UID مشرف الغرفة (فارغ لإزالته)',
                    labelStyle: TextStyle(color: Color(0xFFFFD987)),
                    prefixIcon: Icon(Icons.shield_outlined, color: Color(0xFFFFD987)),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0x66FFD987))),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFFFD987))),
                  )),
                const SizedBox(height: 12),
                Row(children: [
                  const Expanded(child: Text('مستوى الغرفة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                  IconButton(onPressed: roomLevel > 1 ? () => setDialogState(() => roomLevel--) : null,
                    icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFFD987))),
                  Text('$roomLevel', style: const TextStyle(color: Color(0xFFFFE7A8), fontWeight: FontWeight.w900, fontSize: 18)),
                  IconButton(onPressed: roomLevel < 100 ? () => setDialogState(() => roomLevel++) : null,
                    icon: const Icon(Icons.add_circle_outline, color: Color(0xFFFFD987))),
                ]),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE7BD62), foregroundColor: const Color(0xFF082C28)),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  icon: const Icon(Icons.save), label: const Text('حفظ الإعدادات'),
                ),
                TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('إلغاء', style: TextStyle(color: Colors.white70))),
              ],
            )),
          ),
        ),
      ),
    );
    if (saved == true) {
      final name = nameController.text.trim();
      if (name.length < 2) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسم الغرفة يجب أن يكون حرفين على الأقل.')));
      } else {
        try {
          String? newBackgroundUrl;
          String? newPopularUrl;
          if (selectedBackground != null) {
            newBackgroundUrl = await _uploadRoomAsset(selectedBackground!, 'room-backgrounds');
          }
          if (selectedPopularImage != null) {
            newPopularUrl = await _uploadRoomAsset(selectedPopularImage!, 'room-popular-images');
          }
          await FirebaseFunctions.instance.httpsCallable('updateRoomSettings').call({
            'roomId': widget.roomId,
            'title': name,
            'roomLevel': roomLevel,
            'countryCode': countryCode,
            'moderatorUid': moderatorController.text.trim(),
            'allowEntranceEffects': allowEntranceEffects,
            'allowGiftEffects': allowGiftEffects,
            if (newBackgroundUrl != null) 'imageUrl': newBackgroundUrl,
            if (newPopularUrl != null) 'popularImageUrl': newPopularUrl,
          });
          if (mounted) setState(() {
            displayTitle = name;
            if (newBackgroundUrl != null) roomBackgroundUrl = newBackgroundUrl;
            if (newPopularUrl != null) popularImageUrl = newPopularUrl;
          });
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الاسم والبلد والعلم والخلفيات وإعدادات الغرفة.')));
        } on FirebaseFunctionsException catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'تعذر حفظ الإعدادات.')));
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ الصور أو الإعدادات: $e')));
        }
      }
    }
    nameController.dispose();
    moderatorController.dispose();
  }

  Widget _roomImagePickerTile({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: Colors.white.withOpacity(.06),
          border: Border.all(color: const Color(0x88FFD987)),
        ),
        child: Row(children: [
          Icon(icon, color: const Color(0xFFFFD987), size: 25),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Color(0xFFFFE7A8), fontWeight: FontWeight.bold)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ])),
          const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFFFFD987)),
        ]),
      ),
    );
  }

  Future<void> _refreshMicRewardStatus() async {
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('getMicRewardStatus').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        micRewardSeconds = (data['accumulatedSeconds'] as num? ?? 0).toInt();
        micRewardClaimed = data['rewarded'] == true;
      });
    } catch (_) {}
  }

  String _micTime(int seconds) {
    final safe = seconds.clamp(0, 7200);
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final remaining = safe % 60;
    return hours > 0
        ? '$hours ساعة و $minutes دقيقة'
        : minutes > 0 ? '$minutes دقيقة' : '$remaining ثانية';
  }

  Widget _hostDailyMicTask() {
    const target = 7200;
    final progress = (micRewardSeconds / target).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.task_alt, color: Colors.amber),
            const SizedBox(width: 8),
            const Expanded(child: Text('مهام المضيف اليومية',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            Text(micRewardClaimed ? 'مكتملة' : '${(progress * 100).round()}%'),
          ]),
          const SizedBox(height: 5),
          const Text('شغّل المايك لمدة ساعتين اليوم', style: TextStyle(fontSize: 11)),
          const SizedBox(height: 5),
          LinearProgressIndicator(value: progress, minHeight: 6),
          const SizedBox(height: 5),
          Row(children: [
            Expanded(child: Text(micRewardClaimed
                ? 'أنجزت المهمة اليوم!'
                : '${_micTime(micRewardSeconds)} من ساعتين')),
            const Text('50,000 كوينز',
              style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          ]),
          if (micRewardClaimed)
            const Padding(padding: EdgeInsets.only(top: 6),
              child: Text('تمت إضافة مكافأتك إلى المحفظة.')),
        ]),
      ),
    );
  }

  Future<void> _stopMicRewardSession() async {
    micRewardHeartbeat?.cancel();
    micRewardHeartbeat = null;
    if (!micRewardSessionStarted) return;
    micRewardSessionStarted = false;
    try {
      await FirebaseFunctions.instance.httpsCallable('stopMicRewardSession').call();
    } catch (_) {}
  }

  Future<void> toggleMicrophone() async {
    final next = !microphoneOn;
    try {
      if (next) {
        final permission = await Permission.microphone.request();
        if (!permission.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(permission.isPermanentlyDenied
                  ? 'إذن الميكروفون مرفوض نهائياً. فعّله من إعدادات التطبيق.'
                  : 'اسمح لـ LAVORA باستخدام الميكروفون لتتحدث في الغرفة.')),
            );
          }
          return;
        }
      }
      await widget.room.localParticipant?.setMicrophoneEnabled(next);
      if (next && widget.isHost) {
        try {
          await FirebaseFunctions.instance.httpsCallable('startMicRewardSession')
              .call({'roomId': widget.roomId});
          micRewardSessionStarted = true;
          await _refreshMicRewardStatus();
          micRewardHeartbeat?.cancel();
          micRewardHeartbeat = Timer.periodic(const Duration(seconds: 60), (_) async {
            if (!micRewardSessionStarted || !microphoneOn) return;
            try {
              final result = await FirebaseFunctions.instance
                  .httpsCallable('heartbeatMicRewardSession').call();
              final data = Map<String, dynamic>.from(result.data as Map);
              if (mounted) setState(() {
                micRewardSeconds = (data['accumulatedSeconds'] as num? ?? micRewardSeconds).toInt();
                if (data['rewarded'] == true) micRewardClaimed = true;
              });
              if (data['rewardedNow'] == true && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('مبروك! حصلت على 50,000 كوينز لإكمال ساعتين مايك اليوم.')));
              }
            } catch (_) {}
          });
        } catch (_) {
          await widget.room.localParticipant?.setMicrophoneEnabled(false);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر بدء احتساب ساعات المايك.')));
          return;
        }
      } else if (!next && widget.isHost) {
        await _stopMicRewardSession();
      }
      if (mounted) setState(() => microphoneOn = next);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تغيير حالة الميكروفون. تحقق من الإذن.')));
    }
  }

  Future<void> _powerAction(String action) async {
    if (action == 'minimize') {
      setState(() => minimized = true);
    } else if (action == 'share') {
      await Clipboard.setData(ClipboardData(
        text: 'انضم إلى غرفة ${widget.title} على LAVORA\\nرمز الغرفة: ${widget.roomId}',
      ));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ دعوة الغرفة. أرسلها لأصدقائك.')));
    } else if (action == 'exit') {
      await leave();
    }
  }

  Future<void> leave() async {
    if (leaving) return;
    setState(() => leaving = true);
    if (microphoneOn) {
      try { await widget.room.localParticipant?.setMicrophoneEnabled(false); } catch (_) {}
      microphoneOn = false;
    }
    await _stopMicRewardSession();
    await widget.room.disconnect();
    if (mounted) Navigator.pop(context);
  }

  Future<void> sendGift() async {
    try {
      final catalogResult = await FirebaseFunctions.instance.httpsCallable('getGiftCatalog').call();
      final catalogData = Map<String, dynamic>.from(catalogResult.data as Map);
      final gifts = (catalogData['gifts'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!mounted) return;
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('إرسال هدية للمضيف'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: gifts.map<Widget>((gift) {
                  return ListTile(
                    leading: const Icon(Icons.card_giftcard, color: Colors.amber),
                    title: Text((gift['name'] ?? '').toString()),
                    trailing: Text('${gift['coins']} كوينز'),
                    onTap: () => Navigator.pop(dialogContext, gift),
                  );
                }).toList(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
            ],
          );
        },
      );
      if (selected == null) return;
      final requestId = const Uuid().v4();
      await FirebaseFunctions.instance.httpsCallable('sendRoomGift').call({
        'roomId': widget.roomId,
        'giftId': selected['id'],
        'requestId': requestId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تم إرسال ${selected['name']} بنجاح.'),
      ));
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر إرسال الهدية.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الاتصال بخدمة الهدايا.')),
      );
    }
  }

  Future<void> manageSpeaker(bool enabled, [String? selectedUid]) async {
    if (!widget.isHost) return;
    String? targetUid = selectedUid;
    if (targetUid == null) {
      final controller = TextEditingController();
      targetUid = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('منح مقعد متحدث'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'UID المستخدم'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('منح المقعد')),
          ],
        ),
      );
      controller.dispose();
    }
    if (targetUid == null || targetUid.trim().isEmpty) return;
    try {
      await FirebaseFunctions.instance.httpsCallable('setRoomSpeaker').call({
        'roomId': widget.roomId,
        'targetUid': targetUid.trim(),
        'enabled': enabled,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(enabled
            ? 'تم منح المقعد. على المستخدم إعادة دخول الغرفة لتفعيل الميكروفون.'
            : 'تمت إزالة مقعد المتحدث.'),
      ));
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر تحديث مقعد المتحدث.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الاتصال بالخادم.')),
      );
    }
  }
  @override
  void dispose() {
    roomSettingsSubscription?.cancel();
    micRewardHeartbeat?.cancel();
    unawaited(_stopMicRewardSession());
    final player = roomMusicPlayer;
    if (player != null) unawaited(player.dispose());
    widget.room.disconnect();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(children: [
          Expanded(child: Text(minimized ? 'LAVORA • الغرفة مصغّرة' : displayTitle,
            textAlign: TextAlign.left, maxLines: 1, overflow: TextOverflow.ellipsis)),
          IconButton(
            tooltip: 'تصغير / مشاركة / خروج',
            icon: const Icon(Icons.power_settings_new),
            onPressed: () async {
              final action = await showMenu<String>(
                context: context,
                position: const RelativeRect.fromLTRB(0, 80, 12, 0),
                items: const [
                  PopupMenuItem(value: 'minimize', child: ListTile(dense: true, leading: Icon(Icons.remove), title: Text('تصغير الغرفة'))),
                  PopupMenuItem(value: 'share', child: ListTile(dense: true, leading: Icon(Icons.share), title: Text('مشاركة الغرفة'))),
                  PopupMenuItem(value: 'exit', child: ListTile(dense: true, leading: Icon(Icons.logout), title: Text('خروج'))),
                ],
              );
              if (action != null) await _powerAction(action);
            },
          ),
        ]),
      ),
      actions: [
        if (!widget.isHost)
          IconButton(
            tooltip: 'إرسال هدية',
            onPressed: sendGift,
            icon: const Icon(Icons.card_giftcard),
          ),
      ],
    ),
    body: Container(
      decoration: BoxDecoration(
        color: const Color(0xFF080D12),
        image: roomBackgroundUrl.isNotEmpty ? DecorationImage(
          image: CachedNetworkImageProvider(roomBackgroundUrl, maxWidth: 960, maxHeight: 960), fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Colors.black.withOpacity(.48), BlendMode.darken),
        ) : null,
      ),
      child: CustomPaint(
        painter: roomBackgroundUrl.isEmpty &&
                displayTitle.contains('خدمة العملاء')
            ? _SupportOfficePainter()
            : null,
        child: minimized
      ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.graphic_eq, size: 30, color: Colors.amber),
          const SizedBox(height: 8),
          Text('الغرفة مستمرة في الخلفية: ${displayTitle}'),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => setState(() => minimized = false),
            icon: const Icon(Icons.open_in_full), label: const Text('العودة إلى الغرفة')),
          TextButton(onPressed: leaving ? null : leave, child: const Text('إنهاء الاتصال')),
        ]))
      : ListView(padding: const EdgeInsets.all(14), children: [
        const Icon(Icons.graphic_eq, size: 30, color: Colors.amber), const SizedBox(height: 8),
        if (widget.isHost) ...[_hostDailyMicTask(), const SizedBox(height: 7)],
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
          builder: (context, roomSnapshot) {
            final roomData = roomSnapshot.data?.data() ?? {};
            final sharedPopularUrl = (roomData['hostPhotoUrl'] ?? roomData['popularImageUrl'] ?? popularImageUrl).toString();
            return Row(
              textDirection: TextDirection.ltr,
              children: [
                InkWell(
                  onTap: widget.isHost ? _openRoomSettings : null,
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFFFD987), width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 21,
                      backgroundColor: const Color(0xFF176B55),
                      backgroundImage: sharedPopularUrl.isNotEmpty
                          ? CachedNetworkImageProvider(sharedPopularUrl, maxWidth: 120, maxHeight: 120)
                          : null,
                      child: sharedPopularUrl.isEmpty
                          ? const Icon(Icons.stars_rounded, color: Color(0xFFFFD987), size: 22)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(displayTitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                if (widget.isHost)
                  IconButton(
                    tooltip: 'افتح صندوق أدوات الغرفة',
                    visualDensity: VisualDensity.compact,
                    onPressed: _openRoomSettings,
                    icon: const Icon(Icons.settings_applications, color: Color(0xFFFFD987), size: 23),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        Text(widget.isHost ? 'أنت مضيف الغرفة' : 'أنت مستمع في الغرفة',
          style: const TextStyle(fontSize: 11, color: Colors.white70)),
        const SizedBox(height: 7),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('rooms').doc(widget.roomId).snapshots(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            final micCapacity = ((data?['micCapacity'] as num?) ?? 20).toInt().clamp(1, 60).toInt();
            final speakers = (data?['speakers'] as List? ?? [])
                .map((e) => e.toString()).take(micCapacity).toList();
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('مقاعد الميكروفون • $micCapacity',
                      style: const TextStyle(fontWeight: FontWeight.bold))),
                    if (widget.isHost)
                      IconButton(
                        tooltip: 'منح مقعد',
                        onPressed: () => manageSpeaker(true),
                        icon: const Icon(Icons.person_add_alt_1, color: Color(0xFFE7BD62)),
                      ),
                  ]),
                  GridView.count(
                    crossAxisCount: 6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 2,
                    crossAxisSpacing: 2,
                    childAspectRatio: 1.35,
                    children: List.generate(micCapacity, (index) {
                      final occupied = index < speakers.length;
                      final uid = occupied ? speakers[index] : null;
                      final isMe = uid != null && uid == FirebaseAuth.instance.currentUser?.uid;
                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: widget.isHost
                          ? () => occupied
                              ? (isMe ? null : manageSpeaker(false, uid))
                              : manageSpeaker(true)
                          : null,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(shape: BoxShape.circle,
                              border: Border.all(color: occupied ? const Color(0xFFE7BD62) : const Color(0xFF176B55))),
                            child: CircleAvatar(
                              radius: 10,
                              backgroundColor: occupied ? const Color(0xFF176B55) : const Color(0xFF102B2A),
                              child: Icon(occupied ? Icons.mic : Icons.mic_none,
                                color: occupied ? const Color(0xFFFFD987) : const Color(0xFFCDBDD4), size: 13),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(occupied ? (isMe ? 'أنت' : 'متحدث') : 'مقعد ${index + 1}',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 8, color: Color(0xFFFFEBD0))),
                        ]),
                      );
                    }),
                  ),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        RoomPollPanel(roomId: widget.roomId, isHost: widget.isHost),
        const SizedBox(height: 8),
        if (widget.canPublish) FilledButton.icon(onPressed: toggleMicrophone,
          icon: Icon(microphoneOn ? Icons.mic : Icons.mic_off),
          label: Text(microphoneOn ? 'إيقاف الميكروفون' : 'تشغيل الميكروفون'))
        else const Text('أنت مستمع. سيُتاح الميكروفون عند منحك مقعد متحدث.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: leaving ? null : leave,
          icon: const Icon(Icons.call_end), label: const Text('مغادرة الغرفة')),
        if (widget.isHost && widget.onClose != null) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: () async { await widget.onClose!(); if (mounted) await leave(); },
            child: const Text('إغلاق الغرفة نهائياً')),
        ],
      ]),
      ),
    ),
  );
}


class _SupportOfficePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF101C25), Color(0xFF202A31), Color(0xFF101713)],
      ).createShader(rect);
    canvas.drawRect(rect, background);

    final glow = Paint()..color = const Color(0xFFE7BD62).withOpacity(.08);
    canvas.drawCircle(Offset(size.width * .78, size.height * .20), size.width * .38, glow);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height * .72, size.width, size.height * .30),
        const Radius.circular(18),
      ),
      Paint()..color = const Color(0xFF4A3022),
    );
    canvas.drawLine(
      Offset(0, size.height * .73),
      Offset(size.width, size.height * .73),
      Paint()..color = const Color(0xFFE7BD62).withOpacity(.35)..strokeWidth = 2,
    );

    final laptopScreen = Rect.fromLTWH(size.width * .43, size.height * .40, size.width * .39, size.height * .27);
    canvas.drawRRect(
      RRect.fromRectAndRadius(laptopScreen, const Radius.circular(9)),
      Paint()..color = const Color(0xFF18232C),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(laptopScreen.deflate(6), const Radius.circular(5)),
      Paint()..color = const Color(0xFF38515A),
    );
    final laptopBase = Path()
      ..moveTo(size.width * .39, size.height * .68)
      ..lineTo(size.width * .85, size.height * .68)
      ..lineTo(size.width * .90, size.height * .72)
      ..lineTo(size.width * .35, size.height * .72)
      ..close();
    canvas.drawPath(laptopBase, Paint()..color = const Color(0xFF9BA6A8));

    final headsetBand = Rect.fromLTWH(size.width * .12, size.height * .39, size.width * .25, size.height * .27);
    final goldStroke = Paint()
      ..color = const Color(0xFFE7BD62)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawArc(headsetBand, 3.14, 3.14, false, goldStroke);
    final earCupPaint = Paint()..color = const Color(0xFF111820);
    final leftCup = Rect.fromLTWH(size.width * .105, size.height * .53, size.width * .07, size.height * .14);
    final rightCup = Rect.fromLTWH(size.width * .31, size.height * .53, size.width * .07, size.height * .14);
    canvas.drawRRect(RRect.fromRectAndRadius(leftCup, const Radius.circular(12)), earCupPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(rightCup, const Radius.circular(12)), earCupPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(leftCup, const Radius.circular(12)), goldStroke..strokeWidth = 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rightCup, const Radius.circular(12)), goldStroke);

    final title = TextPainter(
      text: const TextSpan(
        text: 'خدمة العملاء',
        style: TextStyle(
          color: Color(0xFFFFE7B0),
          fontSize: 26,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(1, 2))],
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width * .82);
    title.paint(canvas, Offset((size.width - title.width) / 2, size.height * .15));

    final subtitle = TextPainter(
      text: const TextSpan(
        text: 'LAVORA  •  الدعم والمساعدة',
        style: TextStyle(color: Color(0xFFD5C7A8), fontSize: 11, letterSpacing: 1),
      ),
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: size.width * .8);
    subtitle.paint(canvas, Offset((size.width - subtitle.width) / 2, size.height * .15 + title.height + 8));
  }

  @override
  bool shouldRepaint(covariant _SupportOfficePainter oldDelegate) => false;
}
