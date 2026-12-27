import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'lib/screens/login_screen.dart';
import 'lib/screens/rooms_screen.dart';
import 'lib/screens/profile_screen.dart';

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
              ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RoomsPage()),
                ),
                icon: const Icon(Icons.headphones),
                label: const Text('دخول الغرف الصوتية'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfilePage()),
                ),
                icon: const Icon(Icons.person_outline),
                label: const Text('ملفي الشخصي'),
              ),
            ],
          ),
        ),
      );
}

