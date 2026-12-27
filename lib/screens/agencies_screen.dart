import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class AgenciesPage extends StatefulWidget {
  const AgenciesPage({super.key});

  @override
  State<AgenciesPage> createState() => _AgenciesPageState();
}

class _AgenciesPageState extends State<AgenciesPage> {
  bool loading = true;
  bool working = false;
  String? error;
  Map<String, dynamic> dashboard = {};
  List<Map<String, dynamic>> agencies = [];
  List<Map<String, dynamic>> members = [];
  Map<String, dynamic>? ownAgency;

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('getAgencyDashboard').call();
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        dashboard = data;
        agencies = (data['agencies'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map)).toList();
        members = (data['members'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map)).toList();
        ownAgency = data['agency'] == null
            ? null
            : Map<String, dynamic>.from(data['agency'] as Map);
        loading = false;
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() { error = e.message ?? 'تعذر تحميل بيانات الوكالات.'; loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { error = 'تعذر الاتصال بالخادم.'; loading = false; });
    }
  }

  Future<void> createAgency() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إنشاء وكالة جديدة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'اسم الوكالة'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('إنشاء')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().length < 2) return;
    setState(() => working = true);
    try {
      await FirebaseFunctions.instance.httpsCallable('createAgency')
          .call({'name': name.trim()});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إنشاء الوكالة بنجاح.')),
      );
      await loadDashboard();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذر إنشاء الوكالة.')),
      );
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> addMember(String position) async {
    final agency = ownAgency;
    if (agency == null) return;
    final controller = TextEditingController();
    final uid = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(position == 'manager' ? 'إضافة مشرف وكالة' : 'إضافة مضيف'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'UID المستخدم',
            hintText: 'أدخل معرّف الحساب',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('إضافة')),
        ],
      ),
    );
    controller.dispose();
    if (uid == null || uid.isEmpty) return;
    setState(() => working = true);
    try {
      await FirebaseFunctions.instance.httpsCallable('assignAgencyMember').call({
        'agencyId': agency['id'],
        'targetUid': uid,
        'position': position,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تمت إضافة العضو إلى الوكالة.')),
      );
      await loadDashboard();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذرت إضافة العضو.')),
      );
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> removeMember(String targetUid) async {
    final agency = ownAgency;
    if (agency == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إزالة عضو من الوكالة'),
        content: const Text('هل تريد إزالة هذا المستخدم من الوكالة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إزالة')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => working = true);
    try {
      await FirebaseFunctions.instance.httpsCallable('removeAgencyMember').call({
        'agencyId': agency['id'],
        'targetUid': targetUid,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تمت إزالة العضو من الوكالة.')),
      );
      await loadDashboard();
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'تعذرت إزالة العضو.')),
      );
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  String positionLabel(String value) {
    switch (value) {
      case 'owner': return 'مالك الوكالة';
      case 'manager': return 'مشرف الوكالة';
      default: return 'مضيف';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الوكالات'),
        actions: [
          IconButton(onPressed: loading ? null : loadDashboard,
            tooltip: 'تحديث', icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.error_outline, size: 42),
                    const SizedBox(height: 12),
                    Text(error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: loadDashboard,
                      child: const Text('إعادة المحاولة')),
                  ]),
                ))
              : RefreshIndicator(
                  onRefresh: loadDashboard,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (ownAgency != null) ...[
                        Card(child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Row(children: [
                              Icon(Icons.groups, color: Colors.amber),
                              SizedBox(width: 8),
                              Text('وكالتي', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                            ]),
                            const SizedBox(height: 12),
                            Text((ownAgency!['name'] ?? '').toString(),
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 5),
                            SelectableText('رمز الوكالة: ${ownAgency!['code'] ?? ''}'),
                            const SizedBox(height: 14),
                            Text('الأعضاء: ${members.length}'),
                            if (dashboard['canManageMembers'] == true) ...[
                              const SizedBox(height: 12),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                FilledButton.icon(
                                  onPressed: working ? null : () => addMember('host'),
                                  icon: const Icon(Icons.person_add_alt_1),
                                  label: const Text('إضافة مضيف'),
                                ),
                                if (dashboard['canManageManagers'] == true)
                                  OutlinedButton.icon(
                                    onPressed: working ? null : () => addMember('manager'),
                                    icon: const Icon(Icons.supervisor_account),
                                    label: const Text('إضافة مشرف'),
                                  ),
                              ]),
                            ],
                          ]),
                        )),
                        const SizedBox(height: 14),
                        const Text('أعضاء الوكالة',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        if (members.isEmpty)
                          const Card(child: Padding(
                            padding: EdgeInsets.all(18),
                            child: Text('لا يوجد أعضاء في الوكالة بعد.'),
                          )),
                        ...members.map((member) => Card(
                          child: ListTile(
                            leading: CircleAvatar(child: Icon(
                              member['agencyRole'] == 'manager'
                                  ? Icons.supervisor_account : Icons.person)),
                            title: Text((member['displayName'] as String).isEmpty
                                ? 'مستخدم بدون اسم' : member['displayName'] as String),
                            subtitle: Text(positionLabel((member['agencyRole'] ?? 'host').toString())),
                            trailing: (dashboard['canManageMembers'] == true &&
                                    member['uid'] != ownAgency?['ownerUid'] &&
                                    (member['agencyRole'] != 'manager' ||
                                        dashboard['canManageManagers'] == true))
                                ? IconButton(
                                    tooltip: 'إزالة من الوكالة',
                                    onPressed: working
                                        ? null
                                        : () => removeMember((member['uid'] ?? '').toString()),
                                    icon: const Icon(Icons.person_remove_alt_1),
                                  )
                                : const Icon(Icons.verified_user_outlined),
                          ),
                        )),
                      ] else if (dashboard['canCreate'] != true) ...[
                        const Card(child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Column(children: [
                            Icon(Icons.apartment_outlined, size: 48),
                            SizedBox(height: 12),
                            Text('لا يوجد حساب وكالة مرتبط بحسابك حالياً.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.bold)),
                            SizedBox(height: 6),
                            Text('تواصل مع الإدارة لإضافتك إلى وكالة.',
                              textAlign: TextAlign.center),
                          ]),
                        )),
                      ],
                      if (dashboard['canCreate'] == true) ...[
                        Row(children: [
                          const Expanded(child: Text('إدارة الوكالات',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                          FilledButton.icon(
                            onPressed: working ? null : createAgency,
                            icon: const Icon(Icons.add_business),
                            label: const Text('إنشاء وكالة'),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        if (agencies.isEmpty)
                          const Card(child: Padding(
                            padding: EdgeInsets.all(18),
                            child: Text('لم يتم إنشاء وكالات بعد.'),
                          )),
                        ...agencies.map((agency) => Card(
                          child: ListTile(
                            leading: const CircleAvatar(child: Icon(Icons.apartment)),
                            title: Text((agency['name'] ?? '').toString()),
                            subtitle: Text('الرمز: ${agency['code'] ?? ''} • الحالة: ${agency['status'] ?? ''}'),
                            trailing: const Icon(Icons.verified_outlined),
                          ),
                        )),
                      ],
                      const SizedBox(height: 16),
                      const Text(
                        'ملاحظة: إدارة الأعضاء متاحة وفق الصلاحيات. الأرصدة والعمولات والسحب ليست مفعّلة في هذه الشاشة ولا يتم عرض أرقام مالية غير موثقة.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
    );
  }
}
