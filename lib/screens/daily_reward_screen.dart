import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class DailyRewardPage extends StatefulWidget {
  const DailyRewardPage({super.key});
  @override
  State<DailyRewardPage> createState() => _DailyRewardPageState();
}

class _DailyRewardPageState extends State<DailyRewardPage> {
  bool loading = true;
  bool claiming = false;
  bool claimedToday = false;
  int streak = 0;
  int nextStreak = 1;
  Map<String, dynamic> reward = const {};

  @override
  void initState() {
    super.initState();
    loadStatus();
  }

  Future<void> loadStatus() async {
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('dailyRewardStatus').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        claimedToday = data['claimedToday'] == true;
        streak = (data['streak'] as num?)?.toInt() ?? 0;
        nextStreak = (data['nextStreak'] as num?)?.toInt() ?? 1;
        reward = Map<String, dynamic>.from(data['nextReward'] as Map? ?? {});
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  String rewardLabel(Map<String, dynamic> item) {
    switch (item['type']) {
      case 'coins': return '${item['amount'] ?? 5000} كوينز';
      case 'frame': return 'إطار للصورة الشخصية';
      case 'entrance': return 'دخولية مميزة';
      default: return 'مكافأة يومية';
    }
  }

  Future<void> claim() async {
    if (claiming || claimedToday) return;
    setState(() => claiming = true);
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('claimDailyReward').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      final got = Map<String, dynamic>.from(data['reward'] as Map? ?? {});
      if (!mounted) return;
      setState(() {
        claimedToday = true;
        streak = (data['streak'] as num?)?.toInt() ?? nextStreak;
        reward = got;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('مبروك! حصلت على ${rewardLabel(got)}')),
      );
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر استلام المكافأة.')),
      );
      await loadStatus();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الاتصال بالخادم. حاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مكافأة تسجيل الدخول')),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(padding: const EdgeInsets.all(20), children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xFF236B49), Color(0xFF102F26)],
                begin: Alignment.topRight, end: Alignment.bottomLeft,
              ),
            ),
            child: Column(children: [
              const Icon(Icons.card_giftcard, size: 66, color: Color(0xFFE7BD62)),
              const SizedBox(height: 12),
              const Text('هدية كل يوم من لافورا', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('سلسلة تسجيلك: $streak يوم'),
              const SizedBox(height: 18),
              const Text('مكافأتك اليومية: 5,000 كوينز', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: claimedToday || claiming ? null : claim,
                icon: Icon(claimedToday ? Icons.check_circle : Icons.redeem),
                label: Text(claimedToday ? 'استلمت مكافأة اليوم' : claiming ? 'جارٍ الاستلام...' : 'استلم مكافأتك الآن'),
              )),
            ]),
          ),
          const SizedBox(height: 22),
          const Text('جدول المكافآت', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ...List.generate(7, (i) {
            final day = i + 1;
            final item = day == 6
              ? {'type': 'entrance'}
              : day == 7
                ? {'type': 'frame'}
                : {'type': 'coins', 'amount': 5000};
            final label = rewardLabel(item);
            final done = claimedToday ? day <= ((streak - 1) % 7) + 1 : day < ((nextStreak - 1) % 7) + 1;
            return Card(child: ListTile(
              leading: CircleAvatar(
                backgroundColor: done ? Colors.green.withOpacity(.18) : Colors.deepPurple.withOpacity(.2),
                child: Icon(done ? Icons.check : Icons.card_giftcard, color: done ? Colors.green : Colors.amber),
              ),
              title: Text('اليوم $day'),
              subtitle: Text(label),
              trailing: day == ((claimedToday ? streak : nextStreak) - 1) % 7 + 1
                ? const Chip(label: Text('التالي'))
                : null,
            ));
          }),
          const SizedBox(height: 10),
          const Text('تحصل على 5,000 كوينز كل يوم عند تسجيل الدخول واستلام المكافأة. يمكن الاستلام مرة واحدة يومياً.'),
        ]),
  );
}
