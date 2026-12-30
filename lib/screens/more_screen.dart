import 'package:flutter/material.dart';
import 'admin_screen.dart';
import 'agencies_screen.dart';
import 'customer_service_screen.dart';
import 'support_inbox_screen.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE7BD62);
    final items = <_MoreItem>[
      _MoreItem('الوكالات', 'إدارة الوكالات والمضيفين والمشرفين', Icons.groups, const AgenciesPage()),
      _MoreItem('الإدارة والصلاحيات', 'إدارة الرتب وشارات الفريق', Icons.admin_panel_settings, const AdminPage()),
      _MoreItem('خدمة العملاء', 'مركز خدمة العملاء ومتابعة الطلبات', Icons.support_agent, const CustomerServicePage()),
      _MoreItem('صندوق تذاكر الدعم', 'عرض تذاكر الدعم والرد عليها', Icons.inbox, const SupportInboxPage()),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('المزيد من LAVORA')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF28141A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: gold.withOpacity(.55)),
            ),
            child: const Text(
              'كل أدوات المجتمع والإدارة في مكان واحد',
              textDirection: TextDirection.rtl,
              style: TextStyle(color: Color(0xFFFFE8B5), fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          ...items.map((item) => Card(
            color: const Color(0xFF2B151B),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              leading: CircleAvatar(
                radius: 19,
                backgroundColor: gold.withOpacity(.16),
                child: Icon(item.icon, color: gold, size: 21),
              ),
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(item.description),
              trailing: const Icon(Icons.chevron_left, color: gold, size: 20),
              onTap: () => _open(context, item.page),
            ),
          )),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'تُطبّق كل شاشة صلاحيات الحساب من الخادم؛ ظهور القسم لا يمنح المستخدم صلاحية إدارية.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFFD9C5A4)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreItem {
  const _MoreItem(this.title, this.description, this.icon, this.page);
  final String title;
  final String description;
  final IconData icon;
  final Widget page;
}
