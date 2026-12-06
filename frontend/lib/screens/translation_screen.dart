import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import '../widgets/brand_navigation.dart';
import '../widgets/learning_inline_ad_banner.dart';
import '../services/speech_service.dart';
import '../widgets/speech_playback_button.dart';

enum _TranslationDirection { banglaToEnglish, englishToBangla }

enum _TranslationMode { read, exam }

class TranslationScreen extends StatefulWidget {
  const TranslationScreen({super.key, this.service});

  final LearningContentService? service;

  @override
  State<TranslationScreen> createState() => _TranslationScreenState();
}

class _TranslationScreenState extends State<TranslationScreen> {
  _TranslationDirection _direction = _TranslationDirection.banglaToEnglish;
  _TranslationMode _mode = _TranslationMode.read;
  late final Future<List<LearningContent>> _items;

  LearningContentService get _service =>
      widget.service ?? LearningContentService(apiClient);

  @override
  void initState() {
    super.initState();
    _items = _service.list(kind: 'translation');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BrandHeader(),
        body: FutureBuilder<List<LearningContent>>(
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Translation',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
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
                    Text('Translation',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    SizedBox(height: 8),
                    Text('Translation content লোড করা যায়নি'),
                  ],
                ),
              );
            }
            final exercises = (snapshot.data ?? const <LearningContent>[])
                .map(_TranslationExercise.fromContent)
                .toList();

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _TranslationHeader(),
                    const SizedBox(height: 16),
                    SegmentedButton<_TranslationDirection>(
                      segments: const [
                        ButtonSegment(
                          value: _TranslationDirection.banglaToEnglish,
                          icon: Icon(Icons.translate),
                          label: Text('বাংলা → English'),
                        ),
                        ButtonSegment(
                          value: _TranslationDirection.englishToBangla,
                          icon: Icon(Icons.g_translate),
                          label: Text('English → বাংলা'),
                        ),
                      ],
                      selected: {_direction},
                      onSelectionChanged: (value) =>
                          setState(() => _direction = value.first),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<_TranslationMode>(
                      segments: const [
                        ButtonSegment(
                          value: _TranslationMode.read,
                          icon: Icon(Icons.menu_book_outlined),
                          label: Text('Read mode'),
                        ),
                        ButtonSegment(
                          value: _TranslationMode.exam,
                          icon: Icon(Icons.edit_note_outlined),
                          label: Text('Exam mode'),
                        ),
                      ],
                      selected: {_mode},
                      onSelectionChanged: (value) =>
                          setState(() => _mode = value.first),
                    ),
                    const SizedBox(height: 16),
                    if (exercises.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                            child: Text('এখনো কোনো translation যোগ করা হয়নি।')),
                      )
                    else
                      for (var index = 0; index < exercises.length; index++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _TranslationCard(
                            key: ValueKey(
                                '${_mode.name}-${_direction.name}-$index'),
                            number: index + 1,
                            showAd: shouldShowLearningAd(index),
                            exercise: exercises[index],
                            direction: _direction,
                            mode: _mode,
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _TranslationExercise {
  const _TranslationExercise({
    required this.bangla,
    required this.english,
    required this.topic,
  });

  final String bangla;
  final String english;
  final String topic;

  factory _TranslationExercise.fromContent(LearningContent item) =>
      _TranslationExercise(
        bangla: item.title,
        english: item.content,
        topic: item.topic,
      );
}

class _TranslationHeader extends StatelessWidget {
  const _TranslationHeader();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.translate, color: AppConstants.primary, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Translation practice',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('বিষয়ভিত্তিক বাক্য অনুবাদ করুন',
                      style: TextStyle(color: AppConstants.mutedText)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _TranslationCard extends StatefulWidget {
  const _TranslationCard({
    required this.number,
    required this.showAd,
    required this.exercise,
    required this.direction,
    required this.mode,
    super.key,
  });

  final int number;
  final bool showAd;
  final _TranslationExercise exercise;
  final _TranslationDirection direction;
  final _TranslationMode mode;

  @override
  State<_TranslationCard> createState() => _TranslationCardState();
}

class _TranslationCardState extends State<_TranslationCard> {
  final _answerController = TextEditingController();
  bool? _isCorrect;

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  String get _prompt =>
      widget.direction == _TranslationDirection.banglaToEnglish
          ? widget.exercise.bangla
          : widget.exercise.english;

  String get _answer =>
      widget.direction == _TranslationDirection.banglaToEnglish
          ? widget.exercise.english
          : widget.exercise.bangla;

  void _checkAnswer() {
    final normalizedInput = _answerController.text.trim().toLowerCase();
    final normalizedAnswer = _answer.trim().toLowerCase();
    setState(() => _isCorrect = normalizedInput == normalizedAnswer);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${widget.number}.',
                          style: const TextStyle(
                              color: AppConstants.mutedText,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(widget.exercise.topic,
                            style: const TextStyle(
                                color: AppConstants.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(_prompt,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.4)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SpeechPlaybackButton(
                      label: 'প্রশ্ন শুনুন',
                      segments: [
                        SpeechSegment(text: _prompt),
                        if (widget.mode == _TranslationMode.read)
                          SpeechSegment(text: _answer),
                      ],
                    ),
                  ),
                  if (widget.mode == _TranslationMode.read) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F4),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(_answer, style: const TextStyle(height: 1.4)),
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _answerController,
                      onChanged: (_) => setState(() => _isCorrect = null),
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'আপনার অনুবাদ লিখুন',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: 'উত্তর জমা দিন',
                          onPressed: _checkAnswer,
                          icon: const Icon(Icons.send_outlined),
                        ),
                      ),
                    ),
                    if (_isCorrect != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _isCorrect! ? 'সঠিক উত্তর' : 'আবার চেষ্টা করুন',
                        style: TextStyle(
                          color: _isCorrect!
                              ? const Color(0xFF24734C)
                              : AppConstants.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (widget.showAd) const LearningInlineAdBanner(),
        ],
      );
}
