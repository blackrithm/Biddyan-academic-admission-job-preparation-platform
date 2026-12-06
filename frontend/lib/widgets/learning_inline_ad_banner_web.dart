import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class LearningInlineAdBanner extends StatefulWidget {
  const LearningInlineAdBanner({super.key});

  @override
  State<LearningInlineAdBanner> createState() => _LearningInlineAdBannerState();
}

class _LearningInlineAdBannerState extends State<LearningInlineAdBanner> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'learning-inline-ad-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final iframe = web.HTMLIFrameElement()
        ..title = 'Advertisement'
        ..src = Uri.base.resolve('/exam-ad.html?v=2').toString()
        ..style.border = '0'
        ..style.width = '320px'
        ..style.height = '50px'
        ..style.display = 'block'
        ..style.overflow = 'hidden'
        ..setAttribute('scrolling', 'no')
        ..setAttribute(
          'sandbox',
          'allow-scripts allow-same-origin allow-popups allow-top-navigation-by-user-activation',
        );
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Center(
          child: SizedBox(
            width: 320,
            height: 50,
            child: HtmlElementView(viewType: _viewType),
          ),
        ),
      );
}
