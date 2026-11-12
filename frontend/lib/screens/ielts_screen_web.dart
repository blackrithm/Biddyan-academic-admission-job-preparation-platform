import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../widgets/brand_navigation.dart';

class IeltsScreen extends StatefulWidget {
  const IeltsScreen({super.key});

  @override
  State<IeltsScreen> createState() => _IeltsScreenState();
}

class _IeltsScreenState extends State<IeltsScreen> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'ielts-studio-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = Uri.base.resolve('/ielts-preview.html').toString()
        ..title = 'Bidwaan IELTS Studio'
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