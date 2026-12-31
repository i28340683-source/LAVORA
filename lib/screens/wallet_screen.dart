import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  bool loading = true;
  String? error;
  int coins = 0;
  int diamonds = 0;
  int hostEarnings = 0;
  int agencyCommissions = 0;
  List<Map<String, dynamic>> transactions = [];

  @override
  void initState() {
    super.initState();
    loadWallet();
  }

  Future<void> loadWallet() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('getWalletSummary').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        coins = (data['coins'] as num? ?? 0).toInt();
        diamonds = (data['diamonds'] as num? ?? 0).toInt();
        hostEarnings = (data['hostEarningsCoins'] as num? ?? 0).toInt();
        agencyCommissions = (data['agencyCommissions'] as num? ?? 0).toInt();
        transactions = (data['transactions'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item as Map)).toList();
        loading = false;
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() { error = e.message ?? 'تعذر تحميل المحفظة.'; loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { error = 'تعذر الاتصال بالخادم.'; loading = false; });
    }
  }

  String transactionTitle(Map<String, dynamic> item) {
    final description = (item['description'] ?? '').toString();
    if (description.isNotEmpty) return description;
    switch (item['type']) {
      case 'gift_sent': return 'هدية مرسلة';
      case 'gift_received': return 'هدية مستلمة';
      default: return 'حركة رصيد';
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('محفظة LAVORA'),
      actions: [IconButton(onPressed: loading ? null : loadWallet,
        tooltip: 'تحديث', icon: const Icon(Icons.refresh))]),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null
        ? Center(child: Padding(padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.error_outline, size: 42),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: loadWallet, child: const Text('إعادة المحاولة')),
            ])))
        : RefreshIndicator(
            onRefresh: loadWallet,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(child: Padding(padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('محفظة LAVORA', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _WalletBalance(label: 'رصيد العملات', value: coins, icon: Icons.monetization_on)),
                    const SizedBox(width: 10),
                    Expanded(child: _WalletBalance(label: 'رصيد الألماس', value: diamonds, icon: Icons.diamond_outlined)),
                  ]),
                  const SizedBox(height: 12),
                  const Text('الحد الأدنى للسحب: 5,000 ألماسة',
                    style: TextStyle(color: Color(0xFFE7BD62), fontWeight: FontWeight.w700)),
                ]))),
              const SizedBox(height: 12),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('باقات شحن العملات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('ستظهر باقات الشحن عند ربط مزود دفع آمن يدعم بلدك. لا توجد عملية شراء مفعّلة حالياً.',
                    style: TextStyle(fontSize: 12, height: 1.5)),
                ],
              ))),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _BalanceTile(title: 'أرباح هدايا المضيف', value: hostEarnings)),
                const SizedBox(width: 10),
                Expanded(child: _BalanceTile(title: 'عمولات الوكالة', value: agencyCommissions)),
              ]),
              const SizedBox(height: 18),
              const Text('آخر المعاملات', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (transactions.isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(18),
                  child: Text('لا توجد معاملات مسجلة بعد.')))
              else
                ...transactions.map((item) {
                  final coinsDelta = (item['coinsDelta'] as num? ?? 0).toInt();
                  final earningsDelta = (item['earningsDelta'] as num? ?? 0).toInt();
                  final delta = coinsDelta != 0 ? coinsDelta : earningsDelta;
                  return Card(child: ListTile(
                    leading: CircleAvatar(child: Icon(delta < 0 ? Icons.call_made : Icons.call_received)),
                    title: Text(transactionTitle(item)),
                    subtitle: Text((item['createdAt'] ?? 'تاريخ غير متاح').toString()),
                    trailing: Text('${delta > 0 ? '+' : ''}$delta',
                      style: TextStyle(fontWeight: FontWeight.bold,
                        color: delta < 0 ? const Color(0xFF27AE78) : Colors.green)),
                  ));
                }),
              const SizedBox(height: 16),
              const Text('الشحن والسحب النقدي غير مفعّلين بعد. لن يتم قبول دفعات أو طلبات سحب حتى ربط مزود دفع موثوق والتحقق من الدول والرسوم.',
                style: TextStyle(fontSize: 12)),
            ]),
          ),
  );
}

class _BalanceTile extends StatelessWidget {
  const _BalanceTile({required this.title, required this.value});
  final String title;
  final int value;
  @override
  Widget build(BuildContext context) => Card(child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 12)),
      const SizedBox(height: 8),
      Text(value.toString(), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
    ]),
  ));
}
class _WalletBalance extends StatelessWidget {
  const _WalletBalance({required this.label, required this.value, required this.icon});
  final String label;
  final int value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: const Color(0xFF3A2028),
      borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: const Color(0xFFE7BD62), size: 21),
      const SizedBox(height: 7),
      Text(label, style: const TextStyle(fontSize: 12)),
      const SizedBox(height: 4),
      Text(value.toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
    ]),
  );
}
