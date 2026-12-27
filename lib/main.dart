import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'lib/screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = true;
  } on FirebaseException catch (error, stackTrace) {
    debugPrint('LAVORA Firebase initialization failed: ${error.code} - ${error.message}');
    debugPrintStack(stackTrace: stackTrace);
  } catch (error, stackTrace) {
    debugPrint('LAVORA startup configuration error: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  runApp(LavoraApp(firebaseReady: firebaseReady));
}

class LavoraApp extends StatelessWidget {
  const LavoraApp({super.key, required this.firebaseReady});
  final bool firebaseReady;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'LAVORA',
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: const Color(0xFF171326),
          primaryColor: Colors.deepPurple,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFB68CFF),
            brightness: Brightness.dark,
          ),
        ),
        home: LoginScreen(firebaseReady: firebaseReady),
      );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('LAVORA - لافورا'), centerTitle: true),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.mic, size: 85, color: Colors.amber),
              const SizedBox(height: 20),
              const Text('أهلاً بك في لافورا', style: TextStyle(fontSize: 26)),
              const SizedBox(height: 25),
              ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RoomsPage()),
                ),
                child: const Text('دخول الغرف الصوتية'),
              ),
            ],
          ),
        ),
      );
}

class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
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

  Widget room(String name, IconData icon) => Card(
        child: ListTile(
          leading: Icon(icon, color: Colors.amber),
          title: Text(name),
          subtitle: const Text('غرفة LAVORA'),
          trailing: const Icon(Icons.arrow_forward_ios),
        ),
      );
}
