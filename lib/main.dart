
import 'package:flutter/material.dart';

void main() => runApp(const LavoraApp());

class LavoraApp extends StatelessWidget {
  const LavoraApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LAVORA',
      debugShowCheckedModeBanner: false,
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final rooms = ['غرفة الأصدقاء', 'غرفة الغناء', 'غرفة التعارف', 'غرفة الليل'];
    return Scaffold(
      backgroundColor: const Color(0xFF1B1035),
      appBar: AppBar(
        backgroundColor: const Color(0xFF7C3AED),
        title: const Text('LAVORA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: rooms.length,
        itemBuilder: (context, i) => Card(
          color: const Color(0xFF2D1B4E),
          child: ListTile(
            leading: const CircleAvatar(backgroundColor: Color(0xFF7C3AED), child: Icon(Icons.mic, color: Colors.white)),
            title: Text(rooms[i], style: const TextStyle(color: Colors.white, fontSize: 18)),
            subtitle: const Text('12 شخص بالغرفة', style: TextStyle(color: Colors.white70)),
            trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF7C3AED),
        onPressed: () {},
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('إنشاء غرفة', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
