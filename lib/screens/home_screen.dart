import 'package:flutter/material.dart';
import 'rooms_screen.dart';
import 'profile_screen.dart';
import 'wallet_screen.dart';
import 'admin_screen.dart';
import 'agencies_screen.dart';
import 'customer_service_screen.dart';

const _lavoraBg = Color(0xFF1B0D10);
const _lavoraPanel = Color(0xFF2B151B);
const _lavoraGold = Color(0xFFE7BD62);
const _lavoraWine = Color(0xFF5A1E32);

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const RoomsPage(),
      const _UnavailableTab(title: 'اللحظات', icon: Icons.auto_awesome,
        detail: 'سيظهر هنا محتوى اللحظات بعد ربط خدمة النشر والتخزين.'),
      const _UnavailableTab(title: 'الرسائل', icon: Icons.forum_outlined,
        detail: 'المراسلة الخاصة تحتاج إلى تفعيل خدمة المحادثات وقواعد الخصوصية.'),
      const ProfilePage(),
    ];
    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: _lavoraBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: _lavoraBg, foregroundColor: Color(0xFFFFF2D8),
          elevation: 0, centerTitle: true,
        ),
        cardTheme: CardThemeData(
          color: _lavoraPanel, elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: _lavoraGold.withOpacity(.18))),
        ),
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: _lavoraGold, secondary: _lavoraGold,
          surface: _lavoraPanel, onSurface: const Color(0xFFFFF2D8),
        ),
      ),
      child: Scaffold(
        body: IndexedStack(index: selectedIndex, children: pages),
        extendBody: true,
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFF28141A),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _lavoraGold.withOpacity(.75), width: 1.2),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(.35),
                blurRadius: 18, offset: const Offset(0, 7))],
            ),
            child: Row(children: [
              _NavItem(icon: Icons.meeting_room_outlined, label: 'الغرف',
                selected: selectedIndex == 0, onTap: () => setState(() => selectedIndex = 0)),
              _NavItem(icon: Icons.auto_awesome_outlined, label: 'اللحظات',
                selected: selectedIndex == 1, onTap: () => setState(() => selectedIndex = 1)),
              _NavItem(icon: Icons.chat_bubble_outline, label: 'الرسائل',
                selected: selectedIndex == 2, onTap: () => setState(() => selectedIndex = 2)),
              _NavItem(icon: Icons.person_outline, label: 'أنا',
                selected: selectedIndex == 3, onTap: () => setState(() => selectedIndex = 3)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(20), onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
        decoration: BoxDecoration(
          color: selected ? _lavoraGold : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 21, color: selected ? const Color(0xFF321720) : const Color(0xFFD9C5A4)),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
            color: selected ? const Color(0xFF321720) : const Color(0xFFD9C5A4))),
        ]),
      ),
    ),
  );
}

class _UnavailableTab extends StatelessWidget {
  const _UnavailableTab({required this.title, required this.icon, required this.detail});
  final String title;
  final IconData icon;
  final String detail;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('$title • LAVORA')),
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 64, color: _lavoraGold),
        const SizedBox(height: 18),
        Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Text(detail, textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFD9C5A4), height: 1.5)),
      ]),
    )),
  );
}
