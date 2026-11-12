import 'package:flutter/material.dart';

import '../district_map/screens/home_screen.dart' as district_map;
import '../district_map/theme/app_theme.dart' as district_map_theme;
import '../widgets/brand_navigation.dart';

class BangladeshDistrictMapScreen extends StatelessWidget {
  const BangladeshDistrictMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final desktopHeaderHeight =
        DesktopSidebarScope.maybeOf(context) == null ? 0.0 : kToolbarHeight;

    return Theme(
      data: district_map_theme.AppTheme.light,
      child: Padding(
        padding: EdgeInsets.only(top: desktopHeaderHeight),
        child: const district_map.HomeScreen(),
      ),
    );
  }
}