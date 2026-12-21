import 'package:flutter/material.dart';

void main() => runApp(const LavoraApp());

class LavoraApp extends StatelessWidget {
  const LavoraApp({super.key});
  @override
  Widget build(BuildContext context) => const MaterialApp(title: 'LAVORA', debugShowCheckedModeBanner: false, home: HomePage());
}

const bg = Color(0xFF1B1035);
const card = Color(0xFF2D1B4E);
const purple = Color(0xFF7C3AED);

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  final rooms = ['غرفة الأصدقاء', 'غرفة الغناء', 'غرفة التعارف', 'غرفة الليل'];

  void createRoom() {
    final c = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: card,
      title: const Text('إنشاء غرفة', style: TextStyle(color: Colors.white)),
      content: TextField(controller: c, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(hintText: 'اسم الغرفة', hintStyle: TextStyle(color: Colors.white54))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () { if (c.text.trim().isNotEmpty) setState(() => rooms.insert(0, c.text.trim())); Navigator.pop(context); }, child: const Text('إنشاء')),
      ],
    ));
  }

  Widget roomsPage() => ListView.builder(
    padding: const EdgeInsets.all(16), itemCount: rooms.length,
    itemBuilder: (context, i) => Card(color: card, child: ListTile(
      leading: const CircleAvatar(backgroundColor: purple, child: Icon(Icons.mic, color: Colors.white)),
      title: Text(rooms[i], style: const TextStyle(color: Colors.white, fontSize: 18)),
      subtitle: const Text('12 شخص بالغرفة', style: TextStyle(color: Colors.white70)),
      trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomPage(name: rooms[i]))),
    )),
  );

  Widget profilePage() => ListView(padding: const EdgeInsets.all(24), children: const [
    CircleAvatar(radius: 50, backgroundColor: purple, child: Icon(Icons.person, size: 55, color: Colors.white)),
    SizedBox(height: 16),
    Text('اسمي', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
    Text('ID: 100001', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
    SizedBox(height: 24),
    Card(color: card, child: ListTile(leading: Icon(Icons.star, color: Colors.amber), title: Text('المستوى 1', style: TextStyle(color: Colors.white)))),
    Card(color: card, child: ListTile(leading: Icon(Icons.diamond, color: Colors.cyan), title: Text('النقاط: 0', style: TextStyle(color: Colors.white)))),
    Card(color: card, child: ListTile(leading: Icon(Icons.meeting_room, color: Colors.white), title: Text('غرفتي', style: TextStyle(color: Colors.white)))),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(backgroundColor: purple, title: const Text('LAVORA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
    body: index == 0 ? roomsPage() : profilePage(),
    floatingActionButton: index == 0 ? FloatingActionButton.extended(backgroundColor: purple, onPressed: createRoom, icon: const Icon(Icons.add, color: Colors.white), label: const Text('إنشاء غرفة', style: TextStyle(color: Colors.white))) : null,
    bottomNavigationBar: BottomNavigationBar(backgroundColor: card, selectedItemColor: Colors.white, unselectedItemColor: Colors.white54, currentIndex: index, onTap: (i) => setState(() => index = i), items: const [
      BottomNavigationBarItem(icon: Icon(Icons.meeting_room), label: 'الغرف'),
      BottomNavigationBarItem(icon: Icon(Icons.person), label: 'ملفي'),
    ]),
  );
}

class RoomPage extends StatefulWidget {
  final String name;
  const RoomPage({super.key, required this.name});
  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  bool micOn = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    appBar: AppBar(backgroundColor: purple, title: Text(widget.name, style: const TextStyle(color: Colors.white))),
    body: Column(children: [
      Expanded(child: GridView.builder(
        padding: const EdgeInsets.all(20),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 20, crossAxisSpacing: 12),
        itemCount: 12,
        itemBuilder: (_, i) => Column(children: [
          CircleAvatar(radius: 28, backgroundColor: i == 0 ? purple : card, child: Icon(i == 0 ? Icons.person : Icons.event_seat, color: Colors.white)),
          const SizedBox(height: 6),
          Text(i == 0 ? 'أنا' : 'كرسي ${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12)),
        ]),
      )),
      Padding(padding: const EdgeInsets.all(20), child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        FloatingActionButton(backgroundColor: micOn ? Colors.green : Colors.red, onPressed: () => setState(() => micOn = !micOn), child: Icon(micOn ? Icons.mic : Icons.mic_off, color: Colors.white)),
        FloatingActionButton(backgroundColor: purple, onPressed: () => Navigator.pop(context), child: const Icon(Icons.exit_to_app, color: Colors.white)),
      ])),
    ]),
  );
}
