import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'daily_reward_screen.dart';
import 'profile_screen.dart';
import 'rooms_screen.dart';
import 'wallet_screen.dart';
import 'more_screen.dart';

const _lavoraBg = Color(0xFF071A16);
const _lavoraGold = Color(0xFFE7BD62);
const _lavoraMuted = Color(0xFFD7C7A0);
const _lavoraBar = Color(0xFF102D28);

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;

  static const _tabs = <_TabInfo>[
    _TabInfo(label: 'الغرف', icon: Icons.headphones_rounded),
    _TabInfo(label: 'المكافآت', icon: Icons.card_giftcard_rounded),
    _TabInfo(label: 'المحفظة', icon: Icons.account_balance_wallet_rounded),
    _TabInfo(label: 'أنا', icon: Icons.person_rounded),
    _TabInfo(label: 'المزيد', icon: Icons.grid_view_rounded),
  ];

  late final List<Widget> _pages = const [
    RoomsPage(),
    DailyRewardPage(),
    WalletPage(),
    ProfilePage(),
    MorePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: _lavoraBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: _lavoraBg,
          foregroundColor: Color(0xFFFFE9B7),
          elevation: 0,
          centerTitle: true,
        ),
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: _lavoraGold,
          secondary: _lavoraGold,
          surface: const Color(0xFF151B22),
          onSurface: const Color(0xFFF4EBDD),
        ),
      ),
      child: Scaffold(
        body: Column(
          children: [
            const _AnnouncementBanner(),
            Expanded(child: IndexedStack(index: selectedIndex, children: _pages)),
          ],
        ),
        extendBody: true,
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
            decoration: BoxDecoration(
              color: _lavoraBar,
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: _lavoraGold.withOpacity(.55), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.32),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Row(
                children: List.generate(_tabs.length, (index) {
                  final tab = _tabs[index];
                  return Expanded(
                    child: _NavItem(
                      key: ValueKey('lavora-tab-$index'),
                      info: tab,
                      selected: selectedIndex == index,
                      onTap: () {
                        if (selectedIndex != index) {
                          setState(() => selectedIndex = index);
                        }
                      },
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabInfo {
  const _TabInfo({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.info,
    required this.selected,
    required this.onTap,
  });

  final _TabInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground =
        selected ? const Color(0xFF16483D) : _lavoraMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: info.label,
      child: Tooltip(
        message: info.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(
                vertical: 5,
                horizontal: 3,
              ),
              decoration: BoxDecoration(
                color: selected ? _lavoraGold : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.08 : 1,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      info.icon,
                      size: 22,
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    info.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.15,
                      fontWeight:
                          selected ? FontWeight.w900 : FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnnouncementBanner extends StatefulWidget {
  const _AnnouncementBanner();

  @override
  State<_AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends State<_AnnouncementBanner> {
  String? dismissedId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('appAnnouncements')
          .where('published', isEqualTo: true)
          .orderBy('publishedAt', descending: true)
          .limit(1)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }
        final doc = snapshot.data!.docs.first;
        final data = doc.data();
        if (dismissedId == doc.id) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Material(
            color: const Color(0xFF17372F),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  backgroundColor: const Color(0xFF151B22),
                  title: Text(
                    (data['title'] ?? 'تحديث جديد من LAVORA').toString(),
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(color: Color(0xFFE7BD62)),
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if ((data['imageUrl'] ?? '').toString().startsWith('https://'))
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              data['imageUrl'].toString(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          (data['message'] ?? '').toString(),
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('إغلاق'),
                    ),
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_rounded, color: Color(0xFFE7BD62)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        (data['title'] ?? 'تحديث جديد في LAVORA').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إخفاء الإعلان',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => dismissedId = doc.id),
                      icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
