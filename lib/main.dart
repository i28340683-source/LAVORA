import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';

const bgColor = Color(0xFF1A0F05);
const goldColor = Color(0xFFF5C542);
const cardColor = Color(0xFF2A1A0A);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Keep Firebase Auth sessions across browser reloads on Flutter Web.
    if (kIsWeb) {
      await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
    }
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
