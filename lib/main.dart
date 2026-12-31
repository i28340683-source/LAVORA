import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';

const bgColor = Color(0xFF071A16);
const goldColor = Color(0xFFF5C542);
const cardColor = Color(0xFF102A24);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
    // Restore browser-session persistence without blocking the first screen.
    if (kIsWeb) {
      FirebaseAuth.instance
          .setPersistence(Persistence.LOCAL)
          .catchError((Object error) {
        debugPrint('LAVORA auth persistence setup failed: $error');
      });
    }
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
          iconTheme: const IconThemeData(size: 21),
          primaryIconTheme: const IconThemeData(size: 22),
          visualDensity: VisualDensity.standard,
          scaffoldBackgroundColor: bgColor,
          cardColor: cardColor,
          primaryColor: goldColor,
          colorScheme: ColorScheme.fromSeed(
            seedColor: goldColor,
            brightness: Brightness.dark,
            surface: cardColor,
          ),
        ),
        home: LoginScreen(firebaseReady: firebaseReady),
      );
}
