import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class VideoEmbed extends StatefulWidget {
  const VideoEmbed({required this.videoUrl, super.key});

  final String videoUrl;

  @override
  State<VideoEmbed> createState() => _VideoEmbedState();
}

class _VideoEmbedState extends State<VideoEmbed> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'topic-video-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = _embedUrl(widget.videoUrl)
        ..title = 'Embedded video'
        ..allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture'
        ..allowFullscreen = true
        ..referrerPolicy = 'origin'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%';
      return iframe;
    });
  }

  String _embedUrl(String value) {
    final uri = Uri.parse(value);
    final host = uri.host.toLowerCase();
    final isYoutube = host == 'youtu.be' ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com') ||
        host == 'youtube-nocookie.com' ||
        host.endsWith('.youtube-nocookie.com');
    if (isYoutube) {
      final segments = uri.pathSegments;
      final videoId = host == 'youtu.be'
          ? (segments.isEmpty ? '' : segments.first)
          : uri.queryParameters['v'] ??
              (segments.length > 1 &&
                      ['embed', 'shorts', 'live'].contains(segments.first)
                  ? segments[1]
                  : '');
      if (videoId.isNotEmpty) {
        final start = int.tryParse(
          (uri.queryParameters['start'] ?? uri.queryParameters['t'] ?? '')
              .replaceFirst(RegExp(r's$'), ''),
        );
        return Uri.https(
          'www.youtube-nocookie.com',
          '/embed/$videoId',
          {
            'rel': '0',
            if (start != null && start >= 0) 'start': '$start',
          },
        ).toString();
      }
      return value;
    }
    return Uri.https('www.facebook.com', '/plugins/video.php', {
      'href': value,
      'show_text': 'false',
      'allowfullscreen': 'true',
    }).toString();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: HtmlElementView(viewType: _viewType),
        ),
      );
}
