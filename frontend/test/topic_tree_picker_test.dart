import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biddyan/models/models.dart';
import 'package:biddyan/widgets/topic_tree_picker.dart';

void main() {
  testWidgets('filtered topics expand on click and allow Root selection',
      (tester) async {
    const topics = [
      TopicNode(
        id: 'academic',
        name: 'Academic',
        children: [
          TopicNode(
            id: 'ssc',
            name: 'SSC',
            children: [
              TopicNode(
                id: 'bangla',
                name: 'Bangla',
                questionType: 'written',
              ),
            ],
          ),
        ],
      ),
    ];
    String? selectedTopicId;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedTopicId = await showTopicTreePickerDialog(
                  context: context,
                  topics: topics,
                  initialTypeFilter: 'written',
                  includeRoot: true,
                );
              },
              child: const Text('Open picker'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    expect(find.text('Academic'), findsOneWidget);
    expect(find.text('Bangla'), findsNothing);

    await tester.tap(find.text('Academic'));
    await tester.pumpAndSettle();
    expect(find.text('SSC'), findsOneWidget);
    expect(find.text('Bangla'), findsNothing);

    await tester.tap(find.text('SSC'));
    await tester.pumpAndSettle();
    expect(find.text('Bangla'), findsOneWidget);

    await tester.tap(find.text('Bangla'));
    await tester.pumpAndSettle();
    expect(selectedTopicId, 'bangla');

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bangla');
    await tester.pumpAndSettle();
    expect(find.text('Bangla'), findsNWidgets(2));
    expect(find.text('Academic'), findsOneWidget);
    expect(find.text('SSC'), findsOneWidget);

    await tester.tap(find.text('মূল বিষয় (Root)'));
    await tester.pumpAndSettle();
    expect(selectedTopicId, TopicTreePickerDialog.rootTopicValue);
  });

  testWidgets('Video picker only allows selecting Video topics',
      (tester) async {
    const topics = [
      TopicNode(
        id: 'course',
        name: 'Course',
        children: [
          TopicNode(
            id: 'video-topic',
            name: 'Intro video',
            questionType: 'video',
          ),
        ],
      ),
    ];
    String? selectedTopicId;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedTopicId = await showTopicTreePickerDialog(
                  context: context,
                  topics: topics,
                  initialTypeFilter: 'video',
                  selectableQuestionTypes: const {'video'},
                );
              },
              child: const Text('Open picker'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('এই topic নির্বাচন করুন'), findsNothing);
    await tester.tap(find.text('Course'));
    await tester.pumpAndSettle();
    expect(find.text('Intro video'), findsOneWidget);

    await tester.tap(find.text('Intro video'));
    await tester.pumpAndSettle();
    expect(selectedTopicId, 'video-topic');
  });
}
