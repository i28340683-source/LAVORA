import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'lib/screens/login_screen.dart';
import 'lib/screens/home_screen.dart';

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
