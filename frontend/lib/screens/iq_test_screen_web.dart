import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../widgets/brand_navigation.dart';

class IqTestScreen extends StatefulWidget {
  const IqTestScreen({super.key});

  @override
  State<IqTestScreen> createState() => _IqTestScreenState();
}

class _IqTestScreenState extends State<IqTestScreen> {
  static int _nextViewId = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'mindmetric-iq-test-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = Uri.base
            .resolve('/iq-test-preview.html?lang=bn&theme=light')
            .toString()
        ..title = 'MindMetric IQ Test'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%';
      iframe.setAttribute('allow', 'clipboard-write');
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