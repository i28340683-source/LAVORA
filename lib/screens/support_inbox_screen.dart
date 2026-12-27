import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class SupportInboxPage extends StatefulWidget {
  const SupportInboxPage({super.key});
  @override
  State<SupportInboxPage> createState() => _SupportInboxPageState();
}

class _SupportInboxPageState extends State<SupportInboxPage> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> tickets = [];

  @override
  void initState() {
    super.initState();
    loadTickets();
  }

  Future<void> loadTickets() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('listSupportTickets').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      final rows = (data['tickets'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!mounted) return;
      setState(() { tickets = rows; loading = false; });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.code == 'permission-denied'
            ? 'هذا القسم مخصص لموظفي خدمة العملاء والإدارة المخوّلين.'
            : (e.message ?? 'تعذر تحميل طلبات الدعم.');
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() { error = 'تعذر الاتصال بالخادم. حاول تحديث الصفحة.'; loading = false; });
    }
  }

  Future<void> changeStatus(String id, String status) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('updateSupportTicket').call({
        'ticketId': id, 'status': status,
      });
      await loadTickets();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث حالة الطلب وتسجيل العملية.')),
      );
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر تحديث الطلب.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديث الطلب. حاول مرة أخرى.')),
      );
    }
  }

  String statusLabel(String status) {
    switch (status) {
      case 'inProgress': return 'قيد المعالجة';
      case 'resolved': return 'تم الحل';
      default: return 'جديد';
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('صندوق طلبات الدعم'),
      actions: [IconButton(tooltip: 'تحديث', onPressed: loading ? null : loadTickets, icon: const Icon(Icons.refresh))],
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null
        ? Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 44),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: loadTickets, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
            ]),
          ))
        : tickets.isEmpty
          ? const Center(child: Text('لا توجد طلبات دعم حتى الآن.'))
          : RefreshIndicator(
              onRefresh: loadTickets,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: tickets.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final ticket = tickets[index];
                  final id = (ticket['id'] ?? '').toString();
                  final status = (ticket['status'] ?? 'open').toString();
                  final createdAt = (ticket['createdAt'] ?? '').toString();
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text((ticket['subject'] ?? 'طلب دعم').toString(),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                          PopupMenuButton<String>(
                            tooltip: 'تغيير الحالة',
                            onSelected: (value) => changeStatus(id, value),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'open', child: Text('جديد')),
                              PopupMenuItem(value: 'inProgress', child: Text('قيد المعالجة')),
                              PopupMenuItem(value: 'resolved', child: Text('تم الحل')),
                            ],
                            child: Chip(label: Text(statusLabel(status))),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Text((ticket['message'] ?? '').toString()),
                        const Divider(height: 22),
                        Text('UID: \${(ticket['uid'] ?? '').toString()}', style: Theme.of(context).textTheme.bodySmall),
                        if (createdAt.isNotEmpty)
                          Text('تاريخ الإرسال: \${createdAt.replaceFirst('T', ' ').split('.').first}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ),
                  );
                },
              ),
            ),
  );
}
