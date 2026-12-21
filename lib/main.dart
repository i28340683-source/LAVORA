import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: const FirebaseOptions(
    apiKey: 'AIzaSyB1g7idoTcKIxFhYO10kDkiHt2Ru8t3GPk',
    authDomain: 'lavora-2b4b8.firebaseapp.com',
    projectId: 'lavora-2b4b8',
    storageBucket: 'lavora-2b4b8.firebasestorage.app',
    messagingSenderId: '704382458111',
    appId: '1:704382458111:web:bb546cf38548b7a3ec14ca',
  ));
  runApp(const MaterialApp(home: Home(), debugShowCheckedModeBanner: false));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final email = TextEditingController();
  final pass = TextEditingController();
  final name = TextEditingController();
  String msg = '';

  Future<void> auth(bool login) async {
    try {
      if (login) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.text.trim(), password: pass.text.trim());
      } else {
        var c = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text.trim());
        await FirebaseFirestore.instance.collection('users').doc(c.user!.uid).set({'name': name.text.trim(), 'email': email.text.trim()});
      }
      setState(() {});
    } catch (e) { setState(() => msg = '$e'); }
  }

  @override Widget build(BuildContext context) {
    var user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(appBar: AppBar(title: const Text('LAVORA')), body: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
        TextField(controller: email, decoration: const InputDecoration(labelText: 'الإيميل')),
        TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة السر')),
        const SizedBox(height: 20),
        ElevatedButton(onPressed: () => auth(false), child: const Text('إنشاء حساب')),
        TextButton(onPressed: () => auth(true), child: const Text('تسجيل دخول')),
        Text(msg, style: const TextStyle(color: Colors.red)),
      ])));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('الغرف الحقيقية'), actions: [
        IconButton(icon: const Icon(Icons.logout), onPressed: () async { await FirebaseAuth.instance.signOut(); setState(() {}); })
      ]),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('rooms').orderBy('time', descending: true).snapshots(),
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          var docs = s.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('ما في غرف بعد، افتح أول غرفة'));
          return ListView(children: docs.map((d) => ListTile(
            leading: const Icon(Icons.mic),
            title: Text(d['title'] ?? ''),
            subtitle: Text(d['owner'] ?? ''),
          )).toList());
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () async {
          var t = TextEditingController();
          await showDialog(context: context, builder: (c) => AlertDialog(
            title: const Text('غرفة جديدة'),
            content: TextField(controller: t, decoration: const InputDecoration(labelText: 'اسم الغرفة')),
            actions: [TextButton(onPressed: () async {
              await FirebaseFirestore.instance.collection('rooms').add({
                'title': t.text.trim(),
                'owner': user.email,
                'time': FieldValue.serverTimestamp(),
              });
              if (c.mounted) Navigator.pop(c);
            }, child: const Text('افتح'))],
          ));
        },
      ),
    );
  }
}
