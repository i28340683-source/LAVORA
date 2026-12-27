import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'rooms_screen.dart';
import 'profile_screen.dart';
import 'daily_reward_screen.dart';
import 'admin_screen.dart';
import 'customer_service_screen.dart';
import 'agencies_screen.dart';
import 'wallet_screen.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;

  void openComingSoon(String title, String detail) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسناً'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _DashboardHome(
        onRooms: () => setState(() => selectedIndex = 1),
        onWallet: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const WalletPage()),
        ),
        onAgencies: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AgenciesPage()),
        ),
        onAdmin: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AdminPage()),
        ),
        onCustomerService: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CustomerServicePage()),
        ),
      ),
      const RoomsPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.headphones_outlined), selectedIcon: Icon(Icons.headphones), label: 'الغرف'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }
}

class _DashboardHome extends StatelessWidget {
  const _DashboardHome({required this.onRooms, required this.onWallet, required this.onAgencies, required this.onAdmin, required this.onCustomerService});
  final VoidCallback onRooms;
  final VoidCallback onWallet;
  final VoidCallback onAgencies;
  final VoidCallback onAdmin;
  final VoidCallback onCustomerService;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final profile = user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid);
    return Scaffold(
      appBar: AppBar(
        title: const Text('LAVORA • لافورا'),
        centerTitle: true,
        actions: [IconButton(tooltip: 'حسابي', onPressed: () {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfilePage()));
        }, icon: const Icon(Icons.account_circle_outlined))],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  begin: Alignment.topRight, end: Alignment.bottomLeft,
                  colors: [Color(0xFF6542A6), Color(0xFF241B3B), Color(0xFF171326)],
                ),
                border: Border.all(color: const Color(0xFFB68CFF).withOpacity(.35)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.graphic_eq, color: Colors.amber, size: 30),
                  SizedBox(width: 8),
                  Text('LAVORA', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 2)),
                ]),
                const SizedBox(height: 18),
                const Text('صوتك يجمعنا', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
                const SizedBox(height: 7),
                const Text('ادخل غرفتك المفضلة، تعرّف إلى أصدقاء جدد وشارك اللحظات الصوتية.'),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onRooms,
                  icon: const Icon(Icons.headphones),
                  label: const Text('استكشف الغرف الصوتية'),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            if (profile != null)
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: profile.snapshots(),
                builder: (context, snapshot) {
                  final data = snapshot.data?.data();
                  final name = (data?['displayName'] ?? user?.email?.split('@').first ?? 'عضو لافورا').toString();
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text('أهلاً، $name'),
                      subtitle: const Text('نتمنى لك وقتاً ممتعاً في لافورا'),
                      trailing: const Icon(Icons.waving_hand_outlined, color: Colors.amber),
                    ),
                  );
                },
              ),
            const SizedBox(height: 14),
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DailyRewardPage())),
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(children: [
                    CircleAvatar(child: Icon(Icons.card_giftcard, color: Colors.amber)),
                    SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('مكافأة تسجيل الدخول اليومي', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text('اجمع كوينز وإطارات ودخوليات كل يوم'),
                    ])),
                    Icon(Icons.chevron_right),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text('خدمات لافورا', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.18,
              children: [
                _ServiceTile(icon: Icons.mic, title: 'الغرف الصوتية', subtitle: 'استمع وتحدث مباشرة', onTap: onRooms, color: const Color(0xFF8C65D6)),
                _ServiceTile(icon: Icons.account_balance_wallet_outlined, title: 'المحفظة', subtitle: 'الرصيد والمعاملات', onTap: onWallet, color: const Color(0xFF3E9B91)),
                _ServiceTile(icon: Icons.groups_outlined, title: 'الوكالات', subtitle: 'الوكلاء والمشرفون', onTap: onAgencies, color: const Color(0xFFB77B48)),
                _ServiceTile(icon: Icons.admin_panel_settings_outlined, title: 'الإدارة', subtitle: 'إدارة وصلاحيات', onTap: onAdmin, color: const Color(0xFF557FC2)),
                _ServiceTile(icon: Icons.headset_mic_rounded, title: 'خدمة العملاء', subtitle: 'الدعم والمساعدة', onTap: onCustomerService, color: const Color(0xFF48BFAF)),
              ],
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.shield_outlined, color: Colors.amber),
                  const SizedBox(width: 10),
                  Expanded(child: Text('نحافظ على مجتمع آمن ومحترم. يرجى الالتزام بقواعد الاحترام داخل الغرف وعدم مشاركة محتوى مخالف.')),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.icon, required this.title, required this.subtitle, required this.onTap, required this.color});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          CircleAvatar(backgroundColor: color.withOpacity(.18), child: Icon(icon, color: color)),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 4),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    ),
  );
}
