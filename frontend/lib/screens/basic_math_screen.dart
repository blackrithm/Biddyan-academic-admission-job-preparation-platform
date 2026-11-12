import 'package:flutter/material.dart';

import 'math_iq_screen_stub.dart'
  if (dart.library.html) 'math_iq_screen_web.dart' as math_iq;
import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/learning_content_widgets.dart';

class BasicMathScreen extends StatefulWidget {
  const BasicMathScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<BasicMathScreen> createState() => _BasicMathScreenState();
}

class _BasicMathScreenState extends State<BasicMathScreen> {
  String? _selectedTopic;
  String? _selectedSubtopic;
  late Future<List<LearningContent>> _tips;

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _tips = _service.list(kind: 'math_trick');
  }

  @override
  Widget build(BuildContext context) {
    if (math_iq.isMathIqWebEnabled) {
      return const math_iq.MathIqWebScreen();
    }

    return Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: const Text('বেসিক ম্যাথ'),
        ),
        body: FutureBuilder<List<LearningContent>>(
          future: _tips,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Math tips load হয়নি: ${snapshot.error}'));
            }
            final allTips = snapshot.data ?? const <LearningContent>[];
            final topics = allTips.map((item) => item.topic).toSet().toList()
              ..sort();
            final topicTips = _selectedTopic == null
                ? allTips
                : allTips
                    .where((item) => item.topic == _selectedTopic)
                    .toList();
            final subtopics = topicTips
                .map((item) => item.subtopic)
                .where((topic) => topic.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
            final visibleTips = topicTips
                .where((item) =>
                    _selectedSubtopic == null ||
                    item.subtopic == _selectedSubtopic)
                .toList();

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF4EC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calculate_outlined,
                              color: AppConstants.primary, size: 32),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Math Tricks',
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 4),
                                Text('Topic ও subtopic অনুযায়ী shortcut শিখুন',
                                    style: TextStyle(
                                        color: AppConstants.mutedText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('সব topic'),
                              selected: _selectedTopic == null,
                              onSelected: (_) => setState(() {
                                _selectedTopic = null;
                                _selectedSubtopic = null;
                              }),
                            ),
                          ),
                          for (final topic in topics)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(topic),
                                selected: _selectedTopic == topic,
                                onSelected: (_) => setState(() {
                                  _selectedTopic = topic;
                                  _selectedSubtopic = null;
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (subtopics.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: const Text('সব subtopic'),
                                selected: _selectedSubtopic == null,
                                onSelected: (_) =>
                                    setState(() => _selectedSubtopic = null),
                              ),
                            ),
                            for (final subtopic in subtopics)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(subtopic),
                                  selected: _selectedSubtopic == subtopic,
                                  onSelected: (_) => setState(
                                      () => _selectedSubtopic = subtopic),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (visibleTips.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                            child: Text('এখনো কোনো math tip যোগ করা হয়নি।')),
                      )
                    else
                      for (var index = 0; index < visibleTips.length; index++)
                        _MathTipEntry(
                          number: index + 1,
                          item: visibleTips[index],
                        ),
                  ],
                ),
              ),
            );
          },
        ),
        );
      }
}

class _MathTipEntry extends StatelessWidget {
  const _MathTipEntry({required this.number, required this.item});

  final int number;
  final LearningContent item;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          leading: SizedBox(
            width: 30,
            child: Text('$number.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppConstants.mutedText,
                    fontWeight: FontWeight.w700)),
          ),
          title: Text(item.title,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
              '${item.topic}${item.subtopic.isEmpty ? '' : ' • ${item.subtopic}'}'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(item.content, style: const TextStyle(height: 1.55)),
            ),
            if (item.imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LearningContentImage(
                  imageUrl: item.imageUrl,
                  height: 210,
                ),
              ),
            ],
          ],
        ),
      );
}
