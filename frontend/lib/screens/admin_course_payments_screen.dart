import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../providers/providers.dart';
import '../services/course_service.dart';
import '../widgets/brand_navigation.dart';

class AdminCoursePaymentsScreen extends StatefulWidget {
  const AdminCoursePaymentsScreen({super.key});

  @override
  State<AdminCoursePaymentsScreen> createState() =>
      _AdminCoursePaymentsScreenState();
}

class _AdminCoursePaymentsScreenState extends State<AdminCoursePaymentsScreen> {
  late Future<List<Map<String, dynamic>>> _payments;
  String _filter = 'pending';
  bool _reviewing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _payments = CourseService(apiClient).payments();

  Future<void> _review(Map<String, dynamic> payment, String status) async {
    String? note;
    if (status == 'failed') {
      final controller = TextEditingController();
      note = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('পেমেন্ট ব্যর্থ হিসেবে চিহ্নিত করুন'),
          content: TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'কারণ লিখুন')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('বাতিল')),
            FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('সংরক্ষণ')),
          ],
        ),
      );
      controller.dispose();
      if (note == null || note.trim().isEmpty) return;
    } else {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('পেমেন্ট approve করবেন?'),
          content: Text(
              '${payment['student_name']} এখন ${payment['course_title']} কোর্সে enrolled হবে।'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('বাতিল')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Approve ও enroll')),
          ],
        ),
      );
      if (confirm != true) return;
    }
    setState(() => _reviewing = true);
    try {
      await CourseService(apiClient).reviewPayment(
          paymentId: payment['id'].toString(),
          status: status,
          reviewNote: note);
      if (mounted) {
        setState(_load);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(status == 'approved'
                ? 'পেমেন্ট approved; কোর্স unlock হয়েছে।'
                : 'পেমেন্ট failed হিসেবে সংরক্ষণ হয়েছে।')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Course payment review'),
          actions: [
            IconButton(
                tooltip: 'Refresh',
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh))
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _payments,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text(snapshot.error.toString()));
            }
            final all = snapshot.data ?? const [];
            final items = _filter == 'all'
                ? all
                : all.where((payment) => payment['status'] == _filter).toList();
            return Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 940),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.all(14),
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                  value: 'pending', label: Text('Pending')),
                              ButtonSegment(
                                  value: 'approved', label: Text('Approved')),
                              ButtonSegment(
                                  value: 'failed', label: Text('Failed')),
                              ButtonSegment(value: 'all', label: Text('সব')),
                            ],
                            selected: {_filter},
                            onSelectionChanged: (value) =>
                                setState(() => _filter = value.first),
                          )),
                      Expanded(
                          child: items.isEmpty
                              ? const Center(
                                  child: Text(
                                      'এই filter-এ কোনো payment request নেই।'))
                              : ListView.builder(
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 0, 14, 20),
                                  itemCount: items.length,
                                  itemBuilder: (context, index) =>
                                      _CoursePaymentCard(
                                        payment: items[index],
                                        busy: _reviewing,
                                        onApprove: () =>
                                            _review(items[index], 'approved'),
                                        onFail: () =>
                                            _review(items[index], 'failed'),
                                      ))),
                    ])));
          },
        ),
        bottomNavigationBar: BrandBottomNavigation(
            selectedIndex: 4,
            onSelected: (index) =>
                BrandBottomNavigation.navigate(context, index)),
      );
}

class _CoursePaymentCard extends StatelessWidget {
  const _CoursePaymentCard(
      {required this.payment,
      required this.busy,
      required this.onApprove,
      required this.onFail});
  final Map<String, dynamic> payment;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onFail;

  @override
  Widget build(BuildContext context) {
    final pending = payment['status'] == 'pending';
    final provider = switch (payment['provider']) {
      'bkash' => 'bKash',
      'nagad' => 'Nagad',
      'rocket' => 'Rocket',
      _ => payment['provider'].toString(),
    };
    final color = switch (payment['status']) {
      'approved' => const Color(0xFF16845B),
      'failed' => AppConstants.accent,
      _ => AppConstants.golden,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppConstants.surface, borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text(payment['course_title']?.toString() ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w800))),
          Text(payment['status'].toString().toUpperCase(),
              style: TextStyle(color: color, fontWeight: FontWeight.w800))
        ]),
        const SizedBox(height: 4),
        Text(
            '${payment['student_name']}  •  ${payment['student_phone'] ?? ''}'),
        const SizedBox(height: 9),
        Wrap(spacing: 8, runSpacing: 6, children: [
          _PaymentChip(provider),
          _PaymentChip('Send Money'),
          _PaymentChip('৳${payment['amount']}'),
          _PaymentChip('From ${payment['paid_from_number']}'),
          _PaymentChip('Txn ${payment['transaction_id']}'),
        ]),
        if ((payment['review_note'] as String? ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('কারণ: ${payment['review_note']}'),
        ],
        if (pending) ...[
          const Divider(height: 22),
          Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
            OutlinedButton.icon(
                onPressed: busy ? null : onFail,
                icon: const Icon(Icons.block_outlined),
                label: const Text('Payment failed'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppConstants.accent)),
            FilledButton.icon(
                onPressed: busy ? null : onApprove,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Approve ও enroll')),
          ]),
        ],
      ]),
    );
  }
}

class _PaymentChip extends StatelessWidget {
  const _PaymentChip(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
          color: const Color(0xFFF0F4F2),
          borderRadius: BorderRadius.circular(5)),
      child: Text(label, style: const TextStyle(fontSize: 11)));
}
