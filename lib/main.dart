import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      // حط هون نفس قيمك القديمة، ما تغيرهن
      apiKey: 'حط مفتاح API تبعك هون',
      authDomain: 'lavora-2b4b8.firebaseapp.com',
      projectId: 'lavora-2b4b8',
      storageBucket: 'lavora-2b4b8.firebasestorage.app',
      messagingSenderId: '704382458111',
      appId: 'حط معرف التطبيق تبعك هون',
    ),
  );
  runApp(const LavoraApp());
}

const bg = Color(0xFF160A12);
const gold = Color(0xFFF5C542);
const card = Color(0xFF2A1808);

class LavoraApp extends StatelessWidget {
  const LavoraApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LAVORA',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(primary: gold),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator(color: gold)));
          }
          return snap.hasData ? const HomePage() : const LoginPage();
        },
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final pass = TextEditingController();
  String msg = '';

  Future<void> login(bool register) async {
    try {
      if (register) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: email.text.trim(), password: pass.text.trim());
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: email.text.trim(), password: pass.text.trim());
      }
    } catch (e) {
      setState(() => msg = 'غلط بالإيميل أو كلمة السر');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('👑', style: TextStyle(fontSize: 70)),
            const Text('LAVORA', style: TextStyle(color: gold, fontSize: 36, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            TextField(controller: email, decoration: const InputDecoration(labelText: 'الإيميل')),
            TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة السر')),
            if (msg.isNotEmpty) Text(msg, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
              onPressed: () => login(false), child: const Text('تسجيل الدخول'))),
            TextButton(onPressed: () => login(true), child: const Text('إنشاء حساب جديد')),
          ]),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  int banner = 0;
  final pageCtrl = PageController();
  Timer? timer;
  final rooms = <Map<String, String>>[
    {'name': 'Victoria', 'cat': 'شعر وأدب', 'num': '1'},
    {'name': 'Manger', 'cat': 'عام', 'num': '2'},
  ];
  final banners = [
    ['LAVORA · WEEKLY STAR', 'نجوم لافورا الأسبوعية', 'فعاليات وتحديات وغرف مميزة بانتظارك', 'اكتشفي الفعالية ←', '✦'],
    ['LAVORA · ACTIVITIES', 'مساحتك تبدأ بلحظة', 'انضمي إلى الأنشطة واكتشفي مجتمع لافورا', 'عرض الأنشطة ←', '👑'],
    ['LAVORA · COMMUNITY', 'عائلتك وأصدقاؤك', 'اكتشفي الروابط والمساحات المشتركة', 'اكتشفي المزيد ←', '▦'],
  ];

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      banner = (banner + 1) % 3;
      pageCtrl.animateToPage(banner, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  void createRoom() {
    final nameCtrl = TextEditingController();
    String cat = 'عام';
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: card,
      title: const Text('إنشاء روم'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الروم')),
        DropdownButtonFormField<String>(
          value: cat,
          items: ['عام', 'شعر وأدب', 'سهرة', 'طرب', 'تعارف']
              .map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
          onChanged: (v) => cat = v ?? 'عام',
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
          onPressed: () async {
            if (nameCtrl.text.trim().isEmpty) return;
            final name = nameCtrl.text.trim();
            setState(() => rooms.insert(0, {'name': name, 'cat': cat, 'num': '0'}));
            await FirebaseFirestore.instance.collection('rooms').add({
              'name': name, 'cat': cat,
              'owner': FirebaseAuth.instance.currentUser?.uid,
              'createdAt': FieldValue.serverTimestamp(),
            });
            if (mounted) Navigator.pop(context);
          },
          child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ),
      ],
    ));
  }

  Widget homeTab() => Directionality(
    textDirection: TextDirection.rtl,
    child: ListView(padding: const EdgeInsets.all(14), children: [
      const Row(children: [
        Text('✦', style: TextStyle(color: gold, fontSize: 22)), SizedBox(width: 10),
        Icon(Icons.menu_book), SizedBox(width: 10), Icon(Icons.search), SizedBox(width: 14),
        Text('الرئيسية', style: TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.bold)),
        SizedBox(width: 14), Text('الأنشطة'), SizedBox(width: 14), Text('دولة 🌐'),
      ]),
      const SizedBox(height: 14),
      SizedBox(height: 175, child: PageView.builder(
        controller: pageCtrl, itemCount: 3,
        onPageChanged: (i) => setState(() => banner = i),
        itemBuilder: (_, i) {
          final b = banners[i];
          return Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(border: Border.all(color: gold), borderRadius: BorderRadius.circular(20),
              gradient: const RadialGradient(center: Alignment(-0.6, 0), colors: [Color(0xFF7A5514), Color(0xFF2A1808)])),
            child: Stack(children: [
              Positioned(left: 0, top: 20, child: Text(b[4], style: const TextStyle(fontSize: 80, color: Color(0xFFF7EAD0)))),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b[0], style: const TextStyle(color: Color(0xFFFFE9A8), letterSpacing: 2)),
                Text(b[1], style: const TextStyle(color: Color(0xFFFFD95E), fontSize: 26, fontWeight: FontWeight.bold)),
                Text(b[2]), const SizedBox(height: 10),
                ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
                    onPressed: () {}, child: Text(b[3])),
              ]),
            ]),
          );
        },
      )),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (int i = 0; i < 3; i++)
          Container(margin: const EdgeInsets.all(4), height: 8, width: banner == i ? 26 : 8,
            decoration: BoxDecoration(color: banner == i ? Colors.white : Colors.grey, borderRadius: BorderRadius.circular(10))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        for (final c in [
          ['✨ الكاريزما', '👥 ٤', 'حسب مستوى الكاريزما'],
          ['♡ قائمة CP', '◇', 'لا توجد محادثات CP نشطة'],
          ['👑 عائلة', '⊖', 'نظام العائلات غير مفعّل'],
        ])
          Expanded(child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4), padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFDDD6DA), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Text(c[0], style: const TextStyle(color: Color(0xFFC9972F), fontWeight: FontWeight.bold)),
              Text(c[1], style: const TextStyle(fontSize: 26, color: Colors.black87)),
              Text(c[2], style: const TextStyle(color: Colors.grey, fontSize: 11), textAlign: TextAlign.center),
            ]),
          )),
      ]),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Chip(label: Text('${rooms.length} غرفة')),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
            onPressed: createRoom, child: const Text('＋ إنشاء روم')),
      ]),
      const SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: rooms.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.82),
        itemBuilder: (_, i) {
          final r = rooms[i];
          return GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomPage(name: r['name']!))),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: gold), borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(colors: i.isEven ? [const Color(0xFF6D2B4F), bg] : [const Color(0xFF8A5A12), const Color(0xFF241105)])),
              child: Stack(children: [
                Positioned(top: 0, right: 0, child: Chip(label: Text(r['cat']!, style: const TextStyle(color: Color(0xFFFFD95E))))),
                Positioned(top: 0, left: 0, child: Chip(backgroundColor: gold,
                    label: Text('${r['num']} 👑', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
                Positioned(bottom: 0, right: 0, child: Text(r['name']!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              ]),
            ),
          );
        },
      ),
    ]),
  );

  Widget momentsTab() => Directionality(textDirection: TextDirection.rtl,
    child: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('اللحظات', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: Container(padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(14)),
            child: const Text('رائج', textAlign: TextAlign.center, style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))),
        const Expanded(child: Text('الأحدث', textAlign: TextAlign.center)),
        const Expanded(child: Text('متابعة', textAlign: TextAlign.center)),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [for (final c in ['الكل', 'الترفيه', 'الحياة اليومية', 'السفر', 'الموسيقى']) Chip(label: Text(c))]),
      const SizedBox(height: 14),
      Container(padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Silva', style: TextStyle(fontWeight: FontWeight.bold)),
          const Text('@sila777'),
          const Text('إِنَّ الاِبْتِسَامَةَ لَا تُكَلِّفُ شَيْئًا، وَلَكِنَّهَا تَعْنِي الْكَثِيرَ'),
          Container(height: 260, alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(colors: [Color(0xFFA30D26), Color(0xFF3A1628)])),
            child: const Text('🌹', style: TextStyle(fontSize: 70))),
        ])),
    ]));

  Widget meTab() {
    final user = FirebaseAuth.instance.currentUser;
    return Directionality(textDirection: TextDirection.rtl,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          CircleAvatar(backgroundColor: gold, child: IconButton(
            icon: const Icon(Icons.calendar_month, color: Colors.black),
            onPressed: () => showDialog(context: context, builder: (_) => AlertDialog(
              backgroundColor: const Color(0xFF0B3D2E),
              title: const Text('🎁 مكافأة الدخول اليومي', textAlign: TextAlign.center),
              actions: [ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('مكافأتك اليومية'))],
            )))),
          const Text('✦ LAVORA', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 20),
        const CircleAvatar(radius: 75, backgroundColor: Color(0xFF3A1628), child: Text('👤', style: TextStyle(fontSize: 70))),
        const Text('🌍 ايمن ابن لبنان', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Chip(label: Text('⧉ UID: ${user?.uid ?? 'LAVORA-000021'}')),
        const Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          Chip(backgroundColor: gold, label: Text('👑 الإدارة', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
          Chip(backgroundColor: gold, label: Text('VIP ADMIN', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Container(padding: const EdgeInsets.all(20), alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: gold, width: 2), borderRadius: BorderRadius.circular(18), color: const Color(0xFFA30D26)),
              child: const Text('👑 نبيل', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)))),
          const SizedBox(width: 12),
          Expanded(child: Container(padding: const EdgeInsets.all(20), alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: gold, width: 2), borderRadius: BorderRadius.circular(18), color: const Color(0xFF0A7A42)),
              child: const Text('♛ VIP', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)))),
        ]),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
          child: const Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            Column(children: [Text('١', style: TextStyle(color: gold, fontWeight: FontWeight.bold)), Text('المتابعة')]),
            Column(children: [Text('١', style: TextStyle(color: gold, fontWeight: FontWeight.bold)), Text('المعجبون')]),
            Column(children: [Text('١', style: TextStyle(color: gold, fontWeight: FontWeight.bold)), Text('الكاريزما')]),
          ])),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
              child: const Text('COINS · العملات\n٢١٠ Coins'))),
          const SizedBox(width: 12),
          Expanded(child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
              child: const Text('DIAMONDS · الماسات\nغير مفعّل', style: TextStyle(color: gold)))),
        ]),
        const SizedBox(height: 16),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
            onPressed: () {}, child: const Text('زيارة الصفحة')),
        TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('تسجيل الخروج')),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [homeTab(), momentsTab(),
      const Directionality(textDirection: TextDirection.rtl,
          child: Padding(padding: EdgeInsets.all(18), child: Text('الرسائل\n\nلا توجد رسائل جديدة', style: TextStyle(fontSize: 22)))),
      meTab()];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: Directionality(textDirection: TextDirection.rtl,
        child: NavigationBar(
          backgroundColor: const Color(0xFF211106), selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Text('🏠', style: TextStyle(fontSize: 24)), label: 'الغرف'),
            NavigationDestination(icon: Text('🪐', style: TextStyle(fontSize: 24)), label: 'اللحظات'),
            NavigationDestination(icon: Text('💬', style: TextStyle(fontSize: 24)), label: 'الرسائل'),
            NavigationDestination(icon: Text('👑', style: TextStyle(fontSize: 24)), label: 'أنا'),
          ],
        )),
    );
  }
}

class RoomPage extends StatefulWidget {
  final String name;
  const RoomPage({super.key, required this.name});
  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  int support = 20;

  void boom(String txt) => showDialog(context: context, builder: (_) => AlertDialog(
        backgroundColor: Colors.black87,
        title: const Text('💥🎁💥', textAlign: TextAlign.center, style: TextStyle(fontSize: 60)),
        content: Text(txt, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD95E), fontSize: 20)),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('تمام'))],
      ));

  void supportChest() {
    setState(() => support += 20);
    if (support >= 100) {
      setState(() => support = 0);
      boom('💥 انفجر صندوق الدعم! الكل ربح 🎁\n🪙 ✨ 🎁 💎');
    }
  }

  void openBag() {
    final p = [10, 20, 50, 100, 200, 500][Random().nextInt(6)];
    Navigator.pop(context);
    boom('🧧 كيس الحظ: ربحت $p Coins');
  }

  void giftsSheet() => showModalBottomSheet(
        context: context, backgroundColor: const Color(0xFF211106),
        builder: (_) => Directionality(textDirection: TextDirection.rtl,
          child: Padding(padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('الهدايا', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              GridView.count(shrinkWrap: true, crossAxisCount: 4, crossAxisSpacing: 10, mainAxisSpacing: 10, children: [
                for (final g in [
                  ['🌹', 'وردة', '10 Coins'], ['❤️', 'قلب', '20 Coins'],
                  ['👑', 'تاج', '100 Coins'], ['💎', 'ماسة', '200 Coins'],
                  ['🚗', 'سيارة', '500 Coins'], ['🏰', 'قصر', '1000 Coins'],
                ])
                  GestureDetector(
                    onTap: () { Navigator.pop(context); boom('أرسلت ${g[0]} ${g[1]}'); supportChest(); },
                    child: Container(decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(g[0], style: const TextStyle(fontSize: 36)),
                        Text(g[1], style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(g[2], style: const TextStyle(color: gold, fontSize: 11)),
                      ])),
                  ),
                for (final b in ['كيس الحظ', 'كيس الحظ الذهبي'])
                  GestureDetector(
                    onTap: openBag,
                    child: Container(
                      decoration: BoxDecoration(border: Border.all(color: gold, width: 2), borderRadius: BorderRadius.circular(16),
                          gradient: const LinearGradient(colors: [Color(0xFFA30D26), Color(0xFF5C0714)])),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Text('🧧', style: TextStyle(fontSize: 36)),
                        Text(b, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        const Text('افتح واربح', style: TextStyle(color: gold, fontSize: 11)),
                      ])),
                  ),
              ]),
            ]))),
      );

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(backgroundColor: bg, title: Text(widget.name, style: const TextStyle(color: Color(0xFFFFD95E)))),
          body: ListView(padding: const EdgeInsets.all(18), children: [
            GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 4, crossAxisSpacing: 14, mainAxisSpacing: 14, children: [
              for (int i = 0; i < 8; i++)
                Column(children: [
                  CircleAvatar(radius: 32, backgroundColor: card,
                      child: Text(i == 0 ? '👑' : '🎤', style: const TextStyle(fontSize: 28))),
                  Text(i == 0 ? 'المالك' : 'مايك ${i + 1}', style: const TextStyle(color: Colors.grey)),
                ]),
            ]),
            const SizedBox(height: 10),
            // الصندوق تحت المايكات
            GestureDetector(
              onTap: supportChest,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(border: Border.all(color: gold, width: 2), borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(colors: [Color(0xFF5C0714), Color(0xFF8A5A12)])),
                child: Column(children: [
                  const Text('🎁', style: TextStyle(fontSize: 52)),
                  const Text('صندوق الدعم', style: TextStyle(color: Color(0xFFFFD95E), fontSize: 20, fontWeight: FontWeight.bold)),
                  const Text('ادعم وخلّي الصندوق يفجّر 💥'),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: support / 100, color: gold, backgroundColor: Colors.black54),
                  Text('الدعم: $support٪'),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () {}, child: const Text('🎤 مايك'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(onPressed: giftsSheet, child: const Text('🎁 الهدايا'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(onPressed: () {}, child: const Text('💬 رسالة'))),
            ]),
          ]),
        ),
      );
}
