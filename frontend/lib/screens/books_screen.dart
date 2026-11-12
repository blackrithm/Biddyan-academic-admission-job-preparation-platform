import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import 'mobile_dashboard.dart';

class BooksScreen extends StatefulWidget {
  const BooksScreen({super.key});

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  final _search = TextEditingController();
  late Future<_BookLibraryData> _data;
  String? _topicId;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<_BookLibraryData> _load() async {
    final results = await Future.wait<Object>([
      BookService(apiClient).listPublished(),
      TopicService(apiClient).getTree(),
    ]);
    return _BookLibraryData(
      books: results[0] as List<BookSummary>,
      topics: results[1] as List<TopicNode>,
    );
  }

  List<TopicNode> _flattenTopics(List<TopicNode> topics) => [
        for (final topic in topics) ...[
          topic,
          ..._flattenTopics(topic.children),
        ],
      ];

  List<BookSummary> _filter(List<BookSummary> books) {
    final query = _search.text.trim().toLowerCase();
    return books.where((book) {
      final matchesTopic = _topicId == null || book.topicId == _topicId;
      final matchesSearch = query.isEmpty ||
          book.title.toLowerCase().contains(query) ||
          book.subtitle.toLowerCase().contains(query) ||
          book.topicName.toLowerCase().contains(query);
      return matchesTopic && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        drawer: const DashboardDrawer(),
        appBar: const BrandHeader(),
        body: SafeArea(
          child: FutureBuilder<_BookLibraryData>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.menu_book_outlined, size: 38),
                        const SizedBox(height: 12),
                        Text('বই লোড করা যায়নি: ${snapshot.error ?? ''}'),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => setState(() => _data = _load()),
                          icon: const Icon(Icons.refresh),
                          label: const Text('আবার চেষ্টা করুন'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final data = snapshot.data!;
              final books = _filter(data.books);
              final topics = _flattenTopics(data.topics);
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'বই ও নোট',
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'প্রস্তুতির topic অনুযায়ী প্রকাশিত materials পড়ুন।',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 14),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final search = TextField(
                                    controller: _search,
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      prefixIcon: const Icon(Icons.search),
                                      hintText: 'বই বা topic খুঁজুন',
                                      suffixIcon: _search.text.isEmpty
                                          ? null
                                          : IconButton(
                                              tooltip: 'Search মুছুন',
                                              onPressed: () {
                                                _search.clear();
                                                setState(() {});
                                              },
                                              icon: const Icon(Icons.close),
                                            ),
                                    ),
                                  );
                                  final topic = DropdownButtonFormField<String?>(
                                    value: _topicId,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'সব topic',
                                    ),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('সব topic'),
                                      ),
                                      for (final item in topics)
                                        DropdownMenuItem<String?>(
                                          value: item.id,
                                          child: Text(item.name),
                                        ),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => _topicId = value),
                                  );
                                  if (constraints.maxWidth < 620) {
                                    return Column(
                                      children: [
                                        search,
                                        const SizedBox(height: 10),
                                        topic,
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(flex: 2, child: search),
                                      const SizedBox(width: 12),
                                      Expanded(child: topic),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Text(
                                    'প্রকাশিত বই',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(width: 8),
                                  Text('${books.length}'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (books.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                data.books.isEmpty
                                    ? 'এখনো কোনো বই প্রকাশিত হয়নি।'
                                    : 'এই search বা topic-এ কোনো বই নেই।',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                          sliver: SliverList.separated(
                            itemCount: books.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final book = books[index];
                              return Card(
                                margin: EdgeInsets.zero,
                                child: ListTile(
                                  minTileHeight: 72,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFFE1F1ED),
                                    foregroundColor: AppConstants.primary,
                                    child: Icon(_iconFor(book.bookType)),
                                  ),
                                  title: Text(
                                    book.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                      if (book.subtitle.isNotEmpty) book.subtitle,
                                      book.topicName,
                                      _labelFor(book.bookType),
                                    ].join('  •  '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => context.push('/books/${book.id}'),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        bottomNavigationBar: BrandBottomNavigation(
          selectedIndex: 1,
          onSelected: (index) => BrandBottomNavigation.navigate(context, index),
        ),
      );

  static IconData _iconFor(String type) => switch (type) {
        'slides' => Icons.slideshow_outlined,
        'notes' => Icons.note_alt_outlined,
        _ => Icons.menu_book_outlined,
      };

  static String _labelFor(String type) => switch (type) {
        'slides' => 'Slides',
        'notes' => 'Notes',
        _ => 'Book',
      };
}

class _BookLibraryData {
  const _BookLibraryData({required this.books, required this.topics});

  final List<BookSummary> books;
  final List<TopicNode> topics;
}