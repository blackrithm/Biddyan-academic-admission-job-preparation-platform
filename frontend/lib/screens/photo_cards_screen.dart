import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/learning_content_widgets.dart';

class PhotoCardsScreen extends StatefulWidget {
  const PhotoCardsScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<PhotoCardsScreen> createState() => _PhotoCardsScreenState();
}

class _PhotoCardsScreenState extends State<PhotoCardsScreen> {
  String? _selectedTopic;
  String? _selectedPerson;
  late Future<List<LearningContent>> _cards;

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _cards = _service.list(kind: 'photo_card');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('Photo Cards'),
        ),
        body: FutureBuilder<List<LearningContent>>(
          future: _cards,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Photo cards load হয়নি: ${snapshot.error}'));
            }
            final items = snapshot.data ?? const <LearningContent>[];
            final topicItems = _selectedTopic == null
                ? const <LearningContent>[]
                : items.where((item) => item.topic == _selectedTopic).toList();
            final people = topicItems
                .map((item) =>
                    item.subtopic.isEmpty ? item.title : item.subtopic)
                .toSet()
                .toList()
              ..sort();
            final personItems = topicItems.where((item) {
              final person = item.subtopic.isEmpty ? item.title : item.subtopic;
              return _selectedPerson == null || person == _selectedPerson;
            }).toList();
            final topics = items.map((item) => item.topic).toSet().toList()
              ..sort();

            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 800
                    ? 3
                    : constraints.maxWidth > 520
                        ? 2
                        : 1;
                final itemWidth =
                    (constraints.maxWidth - 32 - (columns - 1) * 10) / columns;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _PhotoCardsHeader(),
                    const SizedBox(height: 16),
                    if (_selectedTopic != null)
                      _GalleryPath(
                        topic: _selectedTopic!,
                        person: _selectedPerson,
                        onTopicBack: () => setState(() {
                          _selectedTopic = null;
                          _selectedPerson = null;
                        }),
                        onPersonBack: () =>
                            setState(() => _selectedPerson = null),
                      ),
                    if (_selectedTopic == null)
                      if (topics.isEmpty)
                        const _PhotoEmptyState(
                            message: 'Admin এখনো কোনো photo topic যোগ করেনি।')
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final topic in topics)
                              SizedBox(
                                width: itemWidth,
                                child: _PhotoTopicTile(
                                  title: topic,
                                  count: items
                                      .where((item) => item.topic == topic)
                                      .length,
                                  onTap: () => setState(() {
                                    _selectedTopic = topic;
                                    _selectedPerson = null;
                                  }),
                                ),
                              ),
                          ],
                        )
                    else if (_selectedPerson == null)
                      if (people.isEmpty)
                        const _PhotoEmptyState(
                            message: 'এই topic-এ এখনো কোনো photo person নেই।')
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final person in people)
                              SizedBox(
                                width: itemWidth,
                                child: _PhotoTopicTile(
                                  title: person,
                                  count: topicItems
                                      .where((item) =>
                                          (item.subtopic.isEmpty
                                              ? item.title
                                              : item.subtopic) ==
                                          person)
                                      .length,
                                  icon: Icons.person_outline,
                                  onTap: () =>
                                      setState(() => _selectedPerson = person),
                                ),
                              ),
                          ],
                        )
                    else if (personItems.isEmpty)
                      const _PhotoEmptyState(
                          message: 'কোনো photo card পাওয়া যায়নি।')
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final item in personItems)
                            SizedBox(
                              width: itemWidth,
                              child: _PhotoCardTile(item: item),
                            ),
                        ],
                      ),
                  ],
                );
              },
            );
          },
        ),
      );
}

class _PhotoCardsHeader extends StatelessWidget {
  const _PhotoCardsHeader();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.photo_library_outlined,
                color: AppConstants.primary, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Photo Cards',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Topic থেকে person বেছে তার সব card দেখুন',
                      style: TextStyle(color: AppConstants.mutedText)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _GalleryPath extends StatelessWidget {
  const _GalleryPath({
    required this.topic,
    required this.person,
    required this.onTopicBack,
    required this.onPersonBack,
  });

  final String topic;
  final String? person;
  final VoidCallback onTopicBack;
  final VoidCallback onPersonBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            IconButton(
              tooltip: 'ফিরে যান',
              onPressed: person == null ? onTopicBack : onPersonBack,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                person == null ? topic : '$topic  /  $person',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      );
}

class _PhotoTopicTile extends StatelessWidget {
  const _PhotoTopicTile({
    required this.title,
    required this.count,
    required this.onTap,
    this.icon = Icons.collections_bookmark_outlined,
  });

  final String title;
  final int count;
  final IconData icon;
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
                    color: const Color(0xFFEAF4EC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: AppConstants.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('$countটি card',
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

class _PhotoCardTile extends StatelessWidget {
  const _PhotoCardTile({required this.item});

  final LearningContent item;

  @override
  Widget build(BuildContext context) {
    final imageUrls = item.imageUrls.isNotEmpty
        ? item.imageUrls
        : [item.imageUrl ?? ''];
    return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PhotoImageGallery(
                      imageUrls: imageUrls,
                      height: 360,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 10),
                    Text(item.title,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (item.content.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(item.content),
                    ],
                  ],
                ),
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: _PhotoImageGallery(
                  imageUrls: imageUrls,
                  icon: Icons.photo_outlined,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (item.summary.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(item.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppConstants.mutedText, fontSize: 12)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }
}

class _PhotoImageGallery extends StatefulWidget {
  const _PhotoImageGallery({
    required this.imageUrls,
    this.height,
    this.fit = BoxFit.cover,
    this.icon = Icons.photo_outlined,
  });

  final List<String> imageUrls;
  final double? height;
  final BoxFit fit;
  final IconData icon;

  @override
  State<_PhotoImageGallery> createState() => _PhotoImageGalleryState();
}

class _PhotoImageGalleryState extends State<_PhotoImageGallery> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: widget.imageUrls.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) => LearningContentImage(
                imageUrl: widget.imageUrls[index],
                fit: widget.fit,
                icon: widget.icon,
              ),
            ),
            if (widget.imageUrls.length > 1)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_currentIndex + 1}/${widget.imageUrls.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _PhotoEmptyState extends StatelessWidget {
  const _PhotoEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(28),
        child: Center(child: Text(message)),
      );
}
