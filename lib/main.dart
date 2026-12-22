import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(const LavoraApp());

class LavoraApp extends StatelessWidget {
  const LavoraApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'LAVORA',
        theme: ThemeData.dark(useMaterial3: true),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final banners = const [
    ('⭐ نجوم الأسبوع', Colors.amber),
    ('✨ الكاريزما', Colors.purple),
    ('💎 CP', Colors.cyan),
    ('👨‍👩‍👧 العائلة', Colors.pink),
  ];
  final rooms = ['غرفة لافورا 👑', 'سهرة لبنان 🇱🇧', 'أغاني وطرب 🎤'];
  int banner = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => banner = (banner + 1) % banners.length);
    });
  }

  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  void createRoom() {
    final c = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إنشاء غرفة'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'اسم الغرفة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (c.text.trim().isNotEmpty) setState(() => rooms.insert(0, c.text.trim()));
              Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = banners[banner];
    return Scaffold(
      backgroundColor: const Color(0xFF120826),
      appBar: AppBar(title: const Text('LAVORA 👑'), backgroundColor: Colors.transparent),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createRoom, icon: const Icon(Icons.add), label: const Text('إنشاء غرفة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            child: Container(
              key: ValueKey(banner),
              height: 110, width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(colors: [b.$2, Colors.deepPurple]),
              ),
              child: Text(b.$1, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 20),
          const Text('الغرف', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          for (final r in rooms)
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.mic)),
                title: Text(r),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => RoomPage(name: r))),
              ),
            ),
        ],
      ),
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
  bool exploded = false;
  int support = 0;

  void sendGift(String gift) {
    setState(() { support++; exploded = true; });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('وصلت هدية $gift 🎉')));
    Timer(const Duration(seconds: 2), () { if (mounted) setState(() => exploded = false); });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF120826),
        appBar: AppBar(title: Text(widget.name), backgroundColor: Colors.transparent),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Wrap(
                spacing: 18, runSpacing: 18, alignment: WrapAlignment.center,
                children: [
                  for (int i = 1; i <= 8; i++)
                    Column(children: [
                      CircleAvatar(radius: 32, child: Text('$i')),
                      const Icon(Icons.mic, size: 18),
                    ]),
                ],
              ),
              const SizedBox(height: 24),
              AnimatedScale(
                scale: exploded ? 1.8 : 1.0,
                duration: const Duration(milliseconds: 400),
                child: Text(exploded ? '💥🎁💥' : '🧰', style: const TextStyle(fontSize: 64)),
              ),
              Text('الدعم: $support'),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(onPressed: () => sendGift('🌹'), child: const Text('🌹 هدية')),
                  ElevatedButton(onPressed: () => sendGift('🎒'), child: const Text('🎒 حقيبة الحظ')),
                  ElevatedButton(onPressed: () => sendGift('👑'), child: const Text('👑 تاج')),
                ],
              ),
            ],
          ),
        ),
      );
}
