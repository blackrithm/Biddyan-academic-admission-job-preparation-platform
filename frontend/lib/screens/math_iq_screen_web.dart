import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../widgets/brand_navigation.dart';

const isMathIqWebEnabled = true;

class MathIqWebScreen extends StatefulWidget {
  const MathIqWebScreen({super.key});

  @override
  State<MathIqWebScreen> createState() => _MathIqWebScreenState();
}

class _MathIqWebScreenState extends State<MathIqWebScreen> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'math-iq-course-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = Uri.base.resolve('/math-iq-preview.html').toString()
        ..title = 'বুদ্ধিমান | বেসিক গণিত ও আইকিউ'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%';
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    final desktopHeaderHeight =
        DesktopSidebarScope.maybeOf(context) == null ? 0.0 : kToolbarHeight;

    return Padding(
      padding: EdgeInsets.only(top: desktopHeaderHeight),
      child: HtmlElementView(viewType: _viewType),
    );
  }
}