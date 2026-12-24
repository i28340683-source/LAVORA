import 'package:flutter/material.dart';
import 'lib/screens/login_screen.dart';

void main() {
  runApp(const LavoraApp());
}

class LavoraApp extends StatelessWidget {
  const LavoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LAVORA',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF171326),
        primaryColor: Colors.deepPurple,
      ),
      home: const LoginScreen(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LAVORA - لافورا'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.mic, size: 85, color: Colors.amber),
            const SizedBox(height: 20),
            const Text(
              'أهلاً بك في لافورا',
              style: TextStyle(fontSize: 26),
            ),
            const SizedBox(height: 25),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RoomsPage(),
                  ),
                );
              },
              child: const Text('دخول الغرف الصوتية'),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الغرف الصوتية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          room('مجلس السمر', Icons.groups),
          room('غرفة الأصدقاء', Icons.mic),
          room('غرفة الدعم والهدايا', Icons.card_giftcard),
        ],
      ),
    );
  }

  Widget room(String name, IconData icon) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: Colors.amber),
        title: Text(name),
        subtitle: const Text('غرفة LAVORA'),
        trailing: const Icon(Icons.arrow_forward_ios),
      ),
    );
  }
}
