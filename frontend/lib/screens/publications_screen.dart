import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';

class PublicationsScreen extends StatefulWidget {
  const PublicationsScreen({super.key});

  @override
  State<PublicationsScreen> createState() => _PublicationsScreenState();
}

class _PublicationsScreenState extends State<PublicationsScreen> {
  late Future<List<PublicationItem>> _future;
  String? _selectedType;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();
    _future = PublicationService(apiClient).list();
  }

  @override
  Widget build(BuildContext context) {
    final uri = GoRouterState.of(context).uri;
    final selectedType = _selectedType ?? uri.queryParameters['type'];

    return Scaffold(
      appBar: const BrandHeader(),
      body: FutureBuilder<List<PublicationItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('চাকরি / রুটিন / ফলাফল', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  SizedBox(height: 12),
                  CircularProgressIndicator(),
                ],
              ),
            );
          }
          if (snapshot.hasError) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('চাকরি / রুটিন / ফলাফল', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  SizedBox(height: 8),
                  Text('কন্টেন্ট লোড করা যায়নি'),
                ],
              ),
            );
          }

          final items = (snapshot.data ?? const <PublicationItem>[])
              .where(
                  (item) => selectedType == null || item.type == selectedType)
              .where((item) =>
                  _dateRange == null ||
                  (!DateUtils.dateOnly(item.publishedAt)
                          .isBefore(DateUtils.dateOnly(_dateRange!.start)) &&
                      !DateUtils.dateOnly(item.publishedAt)
                          .isAfter(DateUtils.dateOnly(_dateRange!.end))))
              .toList();

          return LayoutBuilder(
            builder: (context, constraints) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _FilterBar(
                      selectedType: selectedType,
                      onChanged: (value) {
                        setState(() => _selectedType = value);
                        if (value == null) {
                          context.pushReplacement('/publications');
                        } else {
                          context.pushReplacement('/publications?type=$value');
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final range = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2023),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 3650)),
                              initialDateRange: _dateRange,
                            );
                            if (range != null)
                              setState(() => _dateRange = range);
                          },
                          icon: const Icon(Icons.date_range_outlined),
                          label: Text(_dateRange == null
                              ? 'তারিখ দিয়ে ফিল্টার'
                              : '${_formatPublicationDate(_dateRange!.start)} - ${_formatPublicationDate(_dateRange!.end)}'),
                        ),
                        if (_dateRange != null)
                          IconButton(
                            tooltip: 'তারিখ ফিল্টার সরান',
                            onPressed: () => setState(() => _dateRange = null),
                            icon: const Icon(Icons.close),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (items.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                              child: Text('এখনো কোনো প্রকাশনা রেকর্ড নেই।')),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          for (final item in items)
                            SizedBox(
                              width: constraints.maxWidth < 720
                                  ? constraints.maxWidth
                                  : (constraints.maxWidth - 16) / 2,
                              child: _PublicationCard(item: item),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selectedType, required this.onChanged});

  final String? selectedType;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    const types = [
      (value: null, label: 'সব', icon: Icons.apps_outlined),
      (
        value: 'job',
        label: 'চাকরির বিজ্ঞপ্তি',
        icon: Icons.work_history_outlined
      ),
      (
        value: 'routine',
        label: 'পরীক্ষার রুটিন',
        icon: Icons.calendar_month_outlined
      ),
      (value: 'result', label: 'ফলাফল', icon: Icons.fact_check_outlined),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final type in types)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(type.icon, size: 18),
                label: Text(type.label),
                selected: selectedType == type.value,
                onSelected: (_) => onChanged(type.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _PublicationCard extends StatelessWidget {
  const _PublicationCard({required this.item});

  final PublicationItem item;

  @override
  Widget build(BuildContext context) {
    final hasFeatureImage = item.imageUrls.isNotEmpty;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasFeatureImage) ...[
              ClipPath(
                clipper: _FeatureImageClipper(),
                child: SizedBox(
                  width: 116,
                  height: 108,
                  child: _PublicationImage(
                    imageUrl: item.imageUrls.first,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(_iconForType(item.type), color: AppConstants.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.typeLabel,
                          style: const TextStyle(
                            color: AppConstants.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.summary,
                    style: TextStyle(color: AppConstants.mutedText),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.calendar_today_outlined, size: 14),
            Text(_formatPublicationDate(item.publishedAt)),
          ],
        ),
        const SizedBox(height: 18),
        Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/publications/${item.id}'),
                    icon: const Icon(Icons.article_outlined),
                    label: const Text('বিস্তারিত'),
                  ),
                ),
                if (item.pdfUrl.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openPdf(item.pdfUrl),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('PDF দেখুন'),
                    ),
                  ),
                ],
              ],
            ),
            if (item.applyUrl?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () =>
                      _openPublicationUrl(context, item.applyUrl!.trim(), 'Apply page'),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('এপ্লাই নাও'),
                ),
              ),
            ],
          ],
        ),
      ],
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/publications/${item.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: content,
        ),
      ),
    );
  }

  IconData _iconForType(String type) => switch (type) {
        'job' => Icons.work_history_outlined,
        'routine' => Icons.calendar_month_outlined,
        'result' => Icons.fact_check_outlined,
        _ => Icons.description_outlined,
      };

  Future<void> _openPdf(String url) async {
    if (url.isEmpty) return;
    final parsed = Uri.tryParse(url);
    final uri = parsed == null
        ? null
        : parsed.hasScheme
            ? parsed
            : _publicationUri(url);
    if (uri == null) return;
    if (!await canLaunchUrl(uri)) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _FeatureImageClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    const inset = 6.0;
    path.moveTo(size.width * 0.18 + inset, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width - inset, size.height);
    path.lineTo(0, size.height);
    path.lineTo(inset, size.height * 0.1);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class PublicationDetailScreen extends StatefulWidget {
  const PublicationDetailScreen({super.key, required this.publicationId});

  final String publicationId;

  @override
  State<PublicationDetailScreen> createState() =>
      _PublicationDetailScreenState();
}

class _PublicationDetailScreenState extends State<PublicationDetailScreen> {
  late Future<PublicationItem> _item;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      _item = PublicationService(apiClient).get(widget.publicationId);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppConstants.background,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('বিস্তারিত'),
        ),
        body: FutureBuilder<PublicationItem>(
          future: _item,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('তথ্য লোড করা যায়নি: ${snapshot.error ?? ''}'),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => setState(_load),
                      icon: const Icon(Icons.refresh),
                      label: const Text('আবার চেষ্টা করুন'),
                    ),
                  ],
                ),
              );
            }
            final item = snapshot.data!;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    Text(item.typeLabel,
                        style: const TextStyle(
                          color: AppConstants.primary,
                          fontWeight: FontWeight.w800,
                        )),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _formatPublicationDate(item.publishedAt),
                      style: const TextStyle(color: AppConstants.mutedText),
                    ),
                    const SizedBox(height: 18),
                    if (item.summary.isNotEmpty)
                      Text(
                        item.summary,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  height: 1.6,
                                ),
                      ),
                    if (item.summary.isNotEmpty && item.content.isNotEmpty)
                      const Divider(height: 32),
                    if (item.content.isNotEmpty)
                      SelectableText(
                        item.content,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              height: 1.8,
                            ),
                      ),
                    if (item.imageUrls.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      for (final imageUrl in item.imageUrls) ...[
                        _PublicationImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        bottomNavigationBar: FutureBuilder<PublicationItem>(
          future: _item,
          builder: (context, snapshot) {
            final item = snapshot.data;
            if (item == null) return const SizedBox.shrink();
            return _PublicationActions(item: item);
          },
        ),
      );
}

class _PublicationActions extends StatelessWidget {
  const _PublicationActions({required this.item});

  final PublicationItem item;

  @override
  Widget build(BuildContext context) {
    final hasPdf = item.pdfUrl.trim().isNotEmpty;
    final hasApply = item.applyUrl?.trim().isNotEmpty == true;
    if (!hasPdf && !hasApply) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: AppConstants.surface,
          border: Border(
              top: BorderSide(color: Colors.black.withValues(alpha: 0.08))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (hasPdf)
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () =>
                          _openPublicationUrl(context, item.pdfUrl, 'PDF'),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('PDF দেখুন'),
                    ),
                  ),
                if (hasPdf && hasApply) const SizedBox(width: 10),
                if (hasApply)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _openPublicationUrl(
                          context, item.applyUrl!.trim(), 'Apply page'),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('এপ্লাই নাও'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PublicationThumbnail extends StatelessWidget {
  const _PublicationThumbnail({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: _PublicationImage(imageUrl: imageUrl, fit: BoxFit.cover),
        ),
      );
}

class _PublicationImage extends StatelessWidget {
  const _PublicationImage({required this.imageUrl, required this.fit});

  final String imageUrl;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image.network(
        _publicationUri(imageUrl).toString(),
        fit: fit,
        errorBuilder: (_, __, ___) => ColoredBox(
          color: AppConstants.primary.withValues(alpha: 0.08),
          child: const Center(
            child: Icon(Icons.image_not_supported_outlined,
                color: AppConstants.primary),
          ),
        ),
      );
}

Uri _publicationUri(String value) {
  final parsed = Uri.tryParse(value);
  if (parsed == null) return Uri.base;
  if (parsed.hasScheme) return parsed;
  final apiBase = Uri.tryParse(AppConstants.apiBaseUrl);
  return (apiBase?.hasAuthority == true ? apiBase! : Uri.base).resolve(value);
}

Future<void> _openPublicationUrl(
    BuildContext context, String value, String label) async {
  final uri = _publicationUri(value);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label খোলা যায়নি।')),
    );
  }
}

String _formatPublicationDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
