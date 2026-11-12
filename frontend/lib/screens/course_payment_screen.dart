import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../providers/providers.dart';
import '../services/course_service.dart';
import '../widgets/brand_navigation.dart';

const _coursePaymentReceiver = '01301051585';

class CoursePaymentScreen extends ConsumerStatefulWidget {
  const CoursePaymentScreen({super.key, required this.courseId});
  final String courseId;
  @override
  ConsumerState<CoursePaymentScreen> createState() =>
      _CoursePaymentScreenState();
}

class _CoursePaymentScreenState extends ConsumerState<CoursePaymentScreen> {
  static const _providers = ['bkash', 'nagad', 'rocket'];
  static const _labels = {
    'bkash': 'bKash',
    'nagad': 'Nagad',
    'rocket': 'Rocket'
  };
  static const _colors = {
    'bkash': Color(0xFFD12053),
    'nagad': Color(0xFFF07824),
    'rocket': Color(0xFF743A9B),
  };

  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _transaction = TextEditingController();
  late Future<Map<String, dynamic>> _course;
  String _provider = 'bkash';
  bool _submitting = false;
  Map<String, dynamic>? _payment;

  @override
  void initState() {
    super.initState();
    _course = CourseService(apiClient).get(widget.courseId);
  }

  @override
  void dispose() {
    _phone.dispose();
    _transaction.dispose();
    super.dispose();
  }

  Future<void> _copyReceiver() async {
    await Clipboard.setData(const ClipboardData(text: _coursePaymentReceiver));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('পেমেন্ট নম্বর কপি হয়েছে')));
    }
  }

  Future<void> _submit() async {
    if (ref.read(authNotifierProvider).user == null) {
      await context.push(
          '/account?redirect=${Uri.encodeComponent('/courses/${widget.courseId}/pay')}');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final payment = await CourseService(apiClient).submitPayment(
        courseId: widget.courseId,
        provider: _provider,
        paidFromNumber: _phone.text.trim(),
        transactionId: _transaction.text.trim(),
      );
      if (mounted) setState(() => _payment = payment);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
            leading: const AppBackButton(), title: const Text('কোর্স পেমেন্ট')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _course,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text(snapshot.error.toString()));
            }
            final course = snapshot.data!;
            final price =
                double.tryParse(course['price']?.toString() ?? '') ?? 0;
            final paymentRequest = course['paymentRequest'] as Map?;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Text(course['title']?.toString() ?? 'Course',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Mobile banking দিয়ে Send Money করুন'),
                  const SizedBox(height: 16),
                  if (_payment != null)
                    _PaymentNotice(
                        status: _payment!['status']?.toString() ?? 'pending')
                  else if (course['enrolled'] == true)
                    Card(
                        child: ListTile(
                            leading:
                                const Icon(Icons.verified, color: Colors.green),
                            title: const Text('আপনি এই কোর্সে enrolled'),
                            trailing: TextButton(
                                onPressed: () =>
                                    context.go('/courses/${widget.courseId}'),
                                child: const Text('কোর্স খুলুন'))))
                  else if (paymentRequest?['status'] == 'pending')
                    const Card(
                        child: ListTile(
                            leading: Icon(Icons.hourglass_top,
                                color: AppConstants.golden),
                            title: Text('পেমেন্ট যাচাই চলছে'),
                            subtitle: Text(
                                'Admin যাচাই করার পর কোর্সে প্রবেশাধিকার চালু হবে।')))
                  else if (price <= 0)
                    Card(
                        child: ListTile(
                            leading: const Icon(Icons.info_outline),
                            title: const Text('এই কোর্সটি ফ্রি।'),
                            trailing: TextButton(
                                onPressed: () =>
                                    context.go('/courses/${widget.courseId}'),
                                child: const Text('এনরোল করুন'))))
                  else ...[
                    if (paymentRequest?['status'] == 'failed')
                      Card(
                          child: ListTile(
                        leading: const Icon(Icons.error_outline,
                            color: AppConstants.accent),
                        title: const Text('আগের পেমেন্টটি অনুমোদিত হয়নি'),
                        subtitle: Text(paymentRequest?['review_note']
                                    ?.toString()
                                    .isNotEmpty ==
                                true
                            ? paymentRequest!['review_note'].toString()
                            : 'তথ্য যাচাই করে আবার জমা দিন।'),
                      )),
                    _AmountCard(amount: price),
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      segments: [
                        for (final provider in _providers)
                          ButtonSegment(
                              value: provider, label: Text(_labels[provider]!))
                      ],
                      selected: {_provider},
                      onSelectionChanged: _submitting
                          ? null
                          : (selection) =>
                              setState(() => _provider = selection.first),
                      showSelectedIcon: false,
                    ),
                    const SizedBox(height: 12),
                    _ReceiverCard(
                        provider: _labels[_provider]!,
                        color: _colors[_provider]!,
                        onCopy: _copyReceiver),
                    const SizedBox(height: 14),
                    Form(
                        key: _formKey,
                        child: Column(children: [
                          TextFormField(
                            controller: _phone,
                            enabled: !_submitting,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9+ -]'))
                            ],
                            decoration: const InputDecoration(
                                labelText: 'যে নম্বর থেকে টাকা পাঠিয়েছেন',
                                hintText: '01XXXXXXXXX',
                                prefixIcon: Icon(Icons.phone_android)),
                            validator: (value) {
                              final digits = (value ?? '')
                                  .replaceAll(RegExp(r'[\s-]'), '')
                                  .replaceFirst(RegExp(r'^\+?88'), '');
                              return RegExp(r'^01[3-9]\d{8}$').hasMatch(digits)
                                  ? null
                                  : 'সঠিক ১১ সংখ্যার মোবাইল নম্বর লিখুন';
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _transaction,
                            enabled: !_submitting,
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[a-zA-Z0-9-]'))
                            ],
                            decoration: const InputDecoration(
                                labelText: 'Transaction ID',
                                hintText: 'পেমেন্টের SMS থেকে লিখুন',
                                prefixIcon: Icon(Icons.receipt_long_outlined)),
                            validator: (value) =>
                                RegExp(r'^[a-zA-Z0-9-]{5,64}$')
                                        .hasMatch((value ?? '').trim())
                                    ? null
                                    : 'সঠিক Transaction ID লিখুন',
                          ),
                        ])),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send),
                      label: const Text('পেমেন্ট তথ্য জমা দিন'),
                      style: FilledButton.styleFrom(
                          backgroundColor: AppConstants.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15)),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                        'তথ্য জমা দিলে admin পেমেন্ট যাচাই করবেন। Approve হওয়ার পর কোর্সের সব লেসন খুলবে।',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppConstants.mutedText)),
                  ],
                ]),
              ),
            );
          },
        ),
        bottomNavigationBar: BrandBottomNavigation(
            selectedIndex: 2,
            onSelected: (index) =>
                BrandBottomNavigation.navigate(context, index)),
      );
}

class _AmountCard extends StatelessWidget {
  const _AmountCard({required this.amount});
  final double amount;
  @override
  Widget build(BuildContext context) => Card(
          child: ListTile(
        leading: const CircleAvatar(
            backgroundColor: Color(0xFFEAF2F0),
            child:
                Icon(Icons.receipt_long_outlined, color: AppConstants.primary)),
        title: const Text('কোর্স ফি'),
        trailing: Text(
            '৳${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2)}',
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppConstants.primary)),
      ));
}

class _ReceiverCard extends StatelessWidget {
  const _ReceiverCard(
      {required this.provider, required this.color, required this.onCopy});
  final String provider;
  final Color color;
  final VoidCallback onCopy;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                  width: 4,
                  height: 45,
                  decoration: BoxDecoration(
                      color: color, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('$provider Send Money',
                        style: TextStyle(
                            color: color, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text('নিচের নম্বরে কোর্স ফি পাঠান')
                  ]))
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: SelectableText(_coursePaymentReceiver,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0))),
              IconButton(
                  tooltip: 'নম্বর কপি করুন',
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_all_outlined))
            ]),
          ])));
}

class _PaymentNotice extends StatelessWidget {
  const _PaymentNotice({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final approved = status == 'approved';
    final failed = status == 'failed';
    final color = approved
        ? const Color(0xFF16845B)
        : failed
            ? AppConstants.accent
            : AppConstants.golden;
    return Card(
        child: ListTile(
      leading: Icon(
          approved
              ? Icons.verified_outlined
              : failed
                  ? Icons.error_outline
                  : Icons.hourglass_top,
          color: color),
      title: Text(
          approved
              ? 'পেমেন্ট অনুমোদিত'
              : failed
                  ? 'পেমেন্ট যাচাই হয়নি'
                  : 'পেমেন্ট যাচাই চলছে',
          style: TextStyle(color: color, fontWeight: FontWeight.w800)),
      subtitle: Text(approved
          ? 'এখন কোর্সের সব ভিডিও ও নোট দেখতে পারবেন।'
          : failed
              ? 'পেমেন্ট তথ্য দেখে আবার জমা দিন।'
              : 'Admin যাচাই করার পর কোর্সে প্রবেশাধিকার চালু হবে।'),
    ));
  }
}
