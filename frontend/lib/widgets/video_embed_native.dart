import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class VideoEmbed extends StatelessWidget {
  const VideoEmbed({required this.videoUrl, super.key});

  final String videoUrl;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 16 / 9,
        child: Material(
          color: const Color(0xFF102D31),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => launchUrl(
              Uri.parse(videoUrl),
              mode: LaunchMode.externalApplication,
            ),
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_circle_fill, color: Colors.white, size: 54),
                  SizedBox(height: 8),
                  Text(
                    'ভিডিও চালু করুন',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
