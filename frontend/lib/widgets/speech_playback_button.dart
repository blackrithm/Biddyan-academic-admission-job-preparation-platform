import 'package:flutter/material.dart';

import '../services/speech_service.dart';

class SpeechPlaybackButton extends StatelessWidget {
  const SpeechPlaybackButton({
    required this.segments,
    this.label = 'শুনুন',
    this.expanded = false,
    super.key,
  });

  final List<SpeechSegment> segments;
  final String label;
  final bool expanded;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: SpeechPlaybackService.instance,
        builder: (context, _) {
          final service = SpeechPlaybackService.instance;
          final isSpeaking = service.isSpeaking;
          final icon = isSpeaking ? Icons.stop_circle_outlined : Icons.volume_up_outlined;
          final tooltip = isSpeaking ? 'শোনা বন্ধ করুন' : label;
          Future<void> togglePlayback() async {
            if (isSpeaking) {
              await service.stop();
              return;
            }
            await service.speakAll(segments);
            if (context.mounted && service.errorMessage != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 6),
                  content: Text(service.errorMessage!),
                ),
              );
            }
          }

          if (expanded) {
            return FilledButton.icon(
              onPressed: togglePlayback,
              icon: Icon(icon),
              label: Text(isSpeaking ? 'বন্ধ করুন' : label),
            );
          }
          return IconButton.filledTonal(
            tooltip: tooltip,
              onPressed: togglePlayback,
            icon: Icon(icon),
          );
        },
      );
}