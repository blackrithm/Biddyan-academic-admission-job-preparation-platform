import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/learning_content_widgets.dart';

class CurrentAffairsScreen extends StatefulWidget {
  const CurrentAffairsScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<CurrentAffairsScreen> createState() => _CurrentAffairsScreenState();
}

class _CurrentAffairsScreenState extends State<CurrentAffairsScreen> {
  static const _categories = <({String name, IconData icon, Color color})>[
    (name: 'Economics', icon: Icons.query_stats, color: Color(0xFF287A64)),
    (name: 'Politics', icon: Icons.account_balance, color: Color(0xFF486A9B)),
    (name: 'History', icon: Icons.history_edu, color: Color(0xFF9A633B)),
    (
      name: 'Static GK',
      icon: Icons.menu_book_outlined,
      color: Color(0xFF6D63A0)
    ),
    (
      name: 'General Science',
      icon: Icons.science_outlined,
      color: Color(0xFF32808D)
    ),
    (name: 'Geography', icon: Icons.public_outlined, color: Color(0xFF557D45)),
    (name: 'Geopolitics', icon: Icons.travel_explore, color: Color(0xFFB05D48)),
    (name: 'Sports', icon: Icons.sports, color: Color(0xFFBA7A2C)),
    (
      name: 'Entertainment',
      icon: Icons.movie_outlined,
      color: Color(0xFF9A557A)
    ),
  ];

  final _searchController = TextEditingController();
  String? _selectedTopic;
  DateTime? _selectedDate;
  late Future<List<LearningContent>> _news;

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _news = _service.list(kind: 'current_affair');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BrandHeader(),
        body: FutureBuilder<List<LearningContent>>(
          future: _news,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('News load হয়নি: ${snapshot.error}'));
            }
            final allNews = snapshot.data ?? const <LearningContent>[];
            final topicNews = _selectedTopic == null
                ? const <LearningContent>[]
                : allNews
                    .where((item) => item.topic == _selectedTopic)
                    .toList();
            final dates = topicNews
                .map((item) => DateUtils.dateOnly(item.publishedAt.toLocal()))
                .toSet()
                .toList()
              ..sort((a, b) => b.compareTo(a));
            final selectedDate =
                _selectedDate ?? (dates.isEmpty ? null : dates.first);
            final query = _searchController.text.trim().toLowerCase();
            final articles = topicNews.where((item) {
              final dateMatches = selectedDate == null ||
                  DateUtils.dateOnly(item.publishedAt.toLocal()) ==
                      selectedDate;
              final searchMatches = query.isEmpty ||
                  item.title.toLowerCase().contains(query) ||
                  item.summary.toLowerCase().contains(query) ||
                  item.content.toLowerCase().contains(query);
              return dateMatches && searchMatches;
            }).toList();

            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 800
                    ? 3
                    : constraints.maxWidth > 540
                        ? 2
                        : 1;
                final tileWidth =
                    (constraints.maxWidth - 32 - (columns - 1) * 10) / columns;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _CurrentAffairsHeader(),
                    const SizedBox(height: 18),
                    if (_selectedTopic == null) ...[
                      Text('ক্যাটাগরি',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final category in _categories)
                            SizedBox(
                              width: tileWidth,
                              child: _AffairsCategoryTile(
                                name: category.name,
                                icon: category.icon,
                                color: category.color,
                                count: allNews
                                    .where(
                                        (item) => item.topic == category.name)
                                    .length,
                                onTap: () => setState(() {
                                  _selectedTopic = category.name;
                                  _selectedDate = null;
                                  _searchController.clear();
                                }),
                              ),
                            ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'সব category',
                            onPressed: () => setState(() {
                              _selectedTopic = null;
                              _selectedDate = null;
                            }),
                            icon: const Icon(Icons.arrow_back),
                          ),
                          Expanded(
                            child: Text(_selectedTopic!,
                                style: Theme.of(context).textTheme.titleLarge),
                          ),
                        ],
                      ),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: 'এই category-তে news খুঁজুন',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (dates.isNotEmpty) ...[
                        const Text('ডেট',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 72,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: dates.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final date = dates[index];
                              final selected = date == selectedDate;
                              return SizedBox(
                                width: 76,
                                child: Material(
                                  color: selected
                                      ? AppConstants.primary
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () =>
                                        setState(() => _selectedDate = date),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(_monthName(date.month),
                                            style: TextStyle(
                                              color: selected
                                                  ? Colors.white70
                                                  : AppConstants.mutedText,
                                              fontSize: 11,
                                            )),
                                        Text('${date.day}',
                                            style: TextStyle(
                                              color: selected
                                                  ? Colors.white
                                                  : AppConstants.primary,
                                              fontSize: 19,
                                              fontWeight: FontWeight.w800,
                                            )),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (articles.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(28),
                          child: Center(
                              child: Text('এই তারিখে কোনো news পাওয়া যায়নি।')),
                        )
                      else
                        for (final article in articles)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _AffairsArticleCard(article: article),
                          ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      );
}

class CurrentAffairsDetailScreen extends StatefulWidget {
  const CurrentAffairsDetailScreen({required this.articleId, super.key});

  final String articleId;

  @override
  State<CurrentAffairsDetailScreen> createState() =>
      _CurrentAffairsDetailScreenState();
}

class _CurrentAffairsDetailScreenState
    extends State<CurrentAffairsDetailScreen> {
  late Future<LearningContent> _article;

  @override
  void initState() {
    super.initState();
    _article = LearningContentService(apiClient).get(widget.articleId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BrandHeader(),
        body: FutureBuilder<LearningContent>(
          future: _article,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                  child: Text('Article পাওয়া যায়নি: ${snapshot.error}'));
            }
            final article = snapshot.data!;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    LearningContentImage(
                      imageUrl: article.imageUrl,
                      height: 300,
                      icon: Icons.newspaper_outlined,
                    ),
                    const SizedBox(height: 18),
                    Text(article.topic,
                        style: const TextStyle(
                            color: AppConstants.primary,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(article.title,
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(
                        '${_formatDate(article.publishedAt)}  •  ${article.summary}',
                        style: const TextStyle(color: AppConstants.mutedText)),
                    const Divider(height: 28),
                    Text(article.content,
                        style: const TextStyle(fontSize: 16, height: 1.7)),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _CurrentAffairsHeader extends StatelessWidget {
  const _CurrentAffairsHeader();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.newspaper_outlined,
                color: AppConstants.primary, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Current Affairs',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('বিষয়, তারিখ ও ব্যাখ্যাসহ সাম্প্রতিক ঘটনা পড়ুন',
                      style: TextStyle(color: AppConstants.mutedText)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _AffairsCategoryTile extends StatelessWidget {
  const _AffairsCategoryTile({
    required this.name,
    required this.icon,
    required this.color,
    required this.count,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final Color color;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text('$countটি update',
                          style: const TextStyle(
                              color: AppConstants.mutedText, fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
}

class _AffairsArticleCard extends StatelessWidget {
  const _AffairsArticleCard({required this.article});

  final LearningContent article;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () => context.push('/current-affairs/${article.id}'),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LearningContentImage(
                    imageUrl: article.imageUrl,
                    width: 116,
                    height: 92,
                    icon: Icons.newspaper_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(article.topic.toUpperCase(),
                          style: const TextStyle(
                              color: AppConstants.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(article.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, height: 1.25)),
                      const SizedBox(height: 4),
                      Text(article.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppConstants.mutedText, fontSize: 12)),
                      const SizedBox(height: 5),
                      Text(_formatDate(article.publishedAt),
                          style: const TextStyle(
                              color: AppConstants.mutedText, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

String _monthName(int month) => const [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ][month - 1];

String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
