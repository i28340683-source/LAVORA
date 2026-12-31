import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';

const bgColor = Color(0xFF1A0F05);
const goldColor = Color(0xFFF5C542);
const purpleColor = Color(0xFF7650A8);
const cardColor = Color(0xFF2A1A0A);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Render the app immediately. Firebase startup must never hold the entire
  // Flutter web page on a blank screen while the browser loads its SDK.
  runApp(const LavoraApp());
}

class LavoraApp extends StatefulWidget {
  const LavoraApp({super.key});

  @override
  State<LavoraApp> createState() => _LavoraAppState();
}

class _LavoraAppState extends State<LavoraApp> {
  bool _firebaseReady = false;

  @override
  void initState() {
    super.initState();
    _initializeFirebaseInBackground();
  }

  Future<void> _initializeFirebaseInBackground() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (kIsWeb) {
        FirebaseAuth.instance
            .setPersistence(Persistence.LOCAL)
            .catchError((Object error) {
          debugPrint('LAVORA auth persistence setup failed: $error');
        });
      }
      if (mounted) setState(() => _firebaseReady = true);
    } on FirebaseException catch (error, stackTrace) {
      debugPrint('LAVORA Firebase initialization failed: ${error.code} - ${error.message}');
      debugPrintStack(stackTrace: stackTrace);
    } catch (error, stackTrace) {
      debugPrint('LAVORA startup configuration error: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'LAVORA',
        theme: ThemeData.dark().copyWith(
          iconTheme: const IconThemeData(size: 21),
          primaryIconTheme: const IconThemeData(size: 22),
          visualDensity: VisualDensity.standard,
          scaffoldBackgroundColor: bgColor,
          appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF211506), foregroundColor: Color(0xFFF7E8BD), elevation: 0),
          inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Color(0xFF2A1A0A), labelStyle: TextStyle(color: Color(0xFFE6C77A)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF73552B)), borderRadius: BorderRadius.all(Radius.circular(14))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: goldColor, width: 1.5), borderRadius: BorderRadius.all(Radius.circular(14)))),
          cardColor: cardColor,
          primaryColor: goldColor,
          extensions: const <ThemeExtension<dynamic>>[],
          colorScheme: ColorScheme.fromSeed(
            seedColor: goldColor,
            brightness: Brightness.dark,
            surface: cardColor,
          ),
        ),
        home: LoginScreen(firebaseReady: _firebaseReady),
      );
}
