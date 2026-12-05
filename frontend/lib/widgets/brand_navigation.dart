import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

String _safeRouterPath(BuildContext context) {
  try {
    return GoRouterState.of(context).uri.path;
  } catch (_) {
    final routeName = ModalRoute.of(context)?.settings.name;
    if (routeName == null) return '/';
    return routeName.startsWith('/') ? routeName : '/$routeName';
  }
}

class BrandDrawer extends StatelessWidget {
  const BrandDrawer({super.key});

  @override
  Widget build(BuildContext context) => Drawer(
        backgroundColor: const Color(0xFFEAF5F8),
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(
                height: 128,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Image(
                      image: AssetImage('assets/biddyan_logo.png'),
                      width: 92,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              _drawerItem(
                  context, Icons.auto_awesome, 'Bidwaan AI', '/biddyan-ai'),
              _drawerItem(
                  context, Icons.analytics_outlined, 'Performance', '/profile'),
              _drawerItem(
                  context, Icons.card_giftcard, 'Referral Program', null),
              _drawerItem(context, Icons.person_add_alt_1,
                  'Account খুলুন / Login', '/account'),
              const Divider(),
              _drawerItem(
                  context, Icons.support_agent, 'Contact Support', null),
              _drawerItem(context, Icons.help_outline, 'FAQs', null),
              _drawerItem(context, Icons.info_outline, 'About Us', null),
              const Divider(),
              _drawerLink(
                context,
                FontAwesomeIcons.facebook,
                'Facebook',
                Uri.parse('https://www.facebook.com/profile.php?id=61595478541523'),
              ),
              _drawerLink(
                context,
                FontAwesomeIcons.youtube,
                'YouTube',
                Uri.parse('https://www.youtube.com/@Bidwaan'),
              ),
              _drawerLink(
                context,
                FontAwesomeIcons.whatsapp,
                'WhatsApp',
                Uri.parse('https://wa.me/8801999550161'),
              ),
              const Divider(),
              _drawerItem(context, Icons.home_outlined, 'হোম', '/'),
              _drawerItem(context, Icons.menu_book_outlined,
                  'বই ও শিক্ষাসামগ্রী', '/books'),
              _drawerItem(context, Icons.calendar_month_outlined,
                  'পরীক্ষা ক্যালেন্ডার', '/exam-calendar'),
              _drawerItem(
                  context, Icons.edit_calendar_outlined, 'রুটিন', '/routine'),
            ],
          ),
        ),
      );

  static Widget _drawerLink(
    BuildContext context,
    IconData icon,
    String label,
    Uri url,
  ) =>
      ListTile(
        leading: Icon(icon, color: AppConstants.primary),
        title: Text(label),
        trailing: const Icon(Icons.open_in_new),
        onTap: () async {
          Navigator.pop(context);
          await launchUrl(url, mode: LaunchMode.externalApplication);
        },
      );

  static Widget _drawerItem(
          BuildContext context, IconData icon, String label, String? route) =>
      ListTile(
        leading: Icon(icon, color: AppConstants.primary),
        title: Text(label),
        trailing: route == null ? null : const Icon(Icons.chevron_right),
        onTap: route == null
            ? null
            : () {
                Navigator.pop(context);
                context.push(route);
              },
      );
}

class BrandHeader extends StatelessWidget implements PreferredSizeWidget {
  const BrandHeader({
    super.key,
    this.onMenu,
    this.menuOpen = false,
    this.onNotification,
    this.showNotifications = true,
    this.extraActions = const [],
  });

  final ValueChanged<BuildContext>? onMenu;
  final bool menuOpen;
  final VoidCallback? onNotification;
  final bool showNotifications;
  final List<Widget> extraActions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final path = _safeRouterPath(context);
    final desktopSidebar = DesktopSidebarScope.maybeOf(context);
    final narrowHeader = MediaQuery.sizeOf(context).width < 420;

    return AppBar(
      titleSpacing: 0,
      centerTitle: false,
      automaticallyImplyLeading: desktopSidebar == null,
      title: Image.asset(
        'assets/biddyan_logo.png',
        height: narrowHeader ? 36 : 44,
      ),
      leading: desktopSidebar != null
          ? path == '/'
              ? null
              : AppBackButton(onPressed: () => _goBack(context))
          : Builder(
              builder: (context) => path == '/'
                  ? _menuButton(context)
                  : AppBackButton(onPressed: () => _goBack(context)),
            ),
      actions: [
        if (desktopSidebar == null && path != '/')
          Builder(builder: _menuButton),
        if (showNotifications && desktopSidebar == null && !narrowHeader)
          const SupportHeaderAction(),
        if (showNotifications && desktopSidebar == null)
          IconButton(
            tooltip: 'নোটিশ',
            icon: const Badge(
              label: Text('2'),
              child: Icon(Icons.notifications_none),
            ),
            onPressed: onNotification ??
                () {
                  context.push('/notifications');
                },
          ),
        if (desktopSidebar == null) const DesktopAccountAction(),
        ...extraActions,
      ],
    );
  }

  Widget _menuButton(BuildContext context) {
    final desktopSidebar = DesktopSidebarScope.maybeOf(context);
    final expanded = desktopSidebar?.isExpanded ?? menuOpen;
    return IconButton(
      tooltip: desktopSidebar != null
          ? expanded
              ? 'সাইডবার বন্ধ করুন'
              : 'সাইডবার খুলুন'
          : menuOpen
              ? 'মেনু বন্ধ করুন'
              : 'মেনু খুলুন',
      icon: Icon(desktopSidebar == null && menuOpen ? Icons.close : Icons.menu),
      onPressed: () {
        if (desktopSidebar != null) {
          desktopSidebar.onToggle();
        } else if (onMenu != null) {
          onMenu!(context);
        } else {
          _showFallbackMenu(context);
        }
      },
    );
  }

  void _goBack(BuildContext context) {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go('/');
    }
  }

  void _showFallbackMenu(BuildContext context) {
    Scaffold.maybeOf(context)?.openDrawer();
  }
}

class SupportHeaderAction extends StatelessWidget {
  const SupportHeaderAction({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FilledButton.icon(
          onPressed: () async {
            await launchUrl(
              Uri.parse('https://arwf.org/4/d83def81c471f2f591a473dbc3400cc6'),
              mode: LaunchMode.externalApplication,
            );
          },
          icon: const Icon(Icons.paid_outlined, size: 16),
          label: const Text('Bonus'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            shape: const StadiumBorder(),
          ),
        ),
      );
}

class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'পিছনে যান',
        icon: const Icon(Icons.arrow_back),
        onPressed: onPressed ??
            () {
              final router = GoRouter.of(context);
              if (router.canPop()) {
                router.pop();
              } else {
                router.go('/');
              }
            },
      );
}

class BrandMenuButton extends StatelessWidget {
  const BrandMenuButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'মেনু খুলুন',
        icon: const Icon(Icons.menu),
        onPressed: () => _showMenu(context),
      );

  void _showMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(0xFFE8F3F1),
                child: Icon(Icons.menu_book, color: Color(0xFF00343A)),
              ),
              title: Text('Bidwaan',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('আপনার পড়াশোনার shortcuts'),
            ),
            for (final item in _menuItems)
              ListTile(
                leading: Icon(item.$1),
                title: Text(item.$2),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push(item.$3);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  static const _menuItems = [
    (Icons.home_outlined, 'হোম', '/'),
    (Icons.menu_book_outlined, 'বই ও শিক্ষাসামগ্রী', '/books'),
    (Icons.calendar_month_outlined, 'পরীক্ষা ক্যালেন্ডার', '/exam-calendar'),
    (Icons.edit_calendar_outlined, 'রুটিন', '/routine'),
    (Icons.person_outline, 'প্রোফাইল', '/profile'),
    (Icons.auto_awesome_outlined, 'Bidwaan AI', '/biddyan-ai'),
  ];
}

class PersistentFooterScope extends InheritedWidget {
  const PersistentFooterScope({super.key, required super.child});

  static bool isActive(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PersistentFooterScope>() !=
      null;

  @override
  bool updateShouldNotify(PersistentFooterScope oldWidget) => false;
}

class DesktopSidebarScope extends InheritedWidget {
  const DesktopSidebarScope({
    super.key,
    required this.isExpanded,
    required this.onToggle,
    required super.child,
  });

  final bool isExpanded;
  final VoidCallback onToggle;

  static DesktopSidebarScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopSidebarScope>();

  @override
  bool updateShouldNotify(DesktopSidebarScope oldWidget) =>
      isExpanded != oldWidget.isExpanded;
}

class DesktopHeaderSpacer extends StatelessWidget
    implements PreferredSizeWidget {
  const DesktopHeaderSpacer({super.key, required this.visible});

  final bool visible;

  @override
  Size get preferredSize =>
      Size.fromHeight(visible ? kToolbarHeight : 0);

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class DesktopAccountAction extends ConsumerStatefulWidget {
  const DesktopAccountAction({super.key});

  @override
  ConsumerState<DesktopAccountAction> createState() =>
      _DesktopAccountActionState();
}

class _DesktopAccountActionState extends ConsumerState<DesktopAccountAction> {
  UserProfile? _profile;
  String? _requestedUserId;

  Future<void> _loadProfile(String userId) async {
    try {
      final profile = await ProfileService(apiClient).get();
      if (!mounted ||
          ref.read(authNotifierProvider).user?.userId != userId) {
        return;
      }
      setState(() => _profile = profile);
    } catch (_) {
      // Use the demo avatar when profile details are unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return IconButton(
        tooltip: 'সাইন ইন / অ্যাকাউন্ট খুলুন',
        onPressed: () => context.push('/account'),
        icon: const CircleAvatar(
          radius: 19,
          backgroundColor: Color(0xFFDCEDEC),
          child: Icon(Icons.person_outline, color: AppConstants.primary),
        ),
      );
    }

    ref.listen(authNotifierProvider, (previous, next) {
      final userId = next.user?.userId;
      if (userId == _requestedUserId) return;
      _requestedUserId = userId;
      setState(() => _profile = null);
      if (userId != null) _loadProfile(userId);
    });

    final user = ref.watch(authNotifierProvider).user;
    if (user != null && _requestedUserId == null) {
      _requestedUserId = user.userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadProfile(user.userId);
      });
    }

    if (user == null) {
      return IconButton(
        tooltip: 'সাইন ইন / অ্যাকাউন্ট খুলুন',
        onPressed: () => context.push('/account'),
        icon: const CircleAvatar(
          radius: 19,
          backgroundColor: Color(0xFFDCEDEC),
          child: Icon(
            Icons.person_outline,
            color: AppConstants.primary,
            size: 24,
          ),
        ),
      );
    }

    final imageUrl = _profile?.profileImageUrl;
    final ImageProvider<Object>? imageProvider = imageUrl == null
        ? null
        : imageUrl.startsWith('data:image/')
            ? MemoryImage(
                base64Decode(imageUrl.substring(imageUrl.indexOf(',') + 1)))
            : NetworkImage(imageUrl);

    return IconButton(
      tooltip: 'প্রোফাইল: ${user.displayName}',
      onPressed: () => context.go('/profile'),
      icon: CircleAvatar(
        radius: 19,
        backgroundColor: const Color(0xFFDCEDEC),
        child: ClipOval(
          child: imageProvider == null
              ? const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(Icons.person_outline,
                      color: AppConstants.primary, size: 24),
                )
              : Image(
                  image: imageProvider,
                  width: 38,
                  height: 38,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.person_outline,
                    color: AppConstants.primary,
                    size: 24,
                  ),
                ),
        ),
      ),
    );
  }
}

class DesktopSearch extends StatelessWidget {
  const DesktopSearch({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final searchWidth = constraints.maxWidth > 360
              ? 360.0
              : constraints.maxWidth;
          if (searchWidth < 180) return const SizedBox.shrink();

          return Center(
            child: SizedBox(
              width: searchWidth,
              child: const _DesktopSearchField(),
            ),
          );
        },
      );
}

class _DesktopSearchField extends StatefulWidget {
  const _DesktopSearchField();

  @override
  State<_DesktopSearchField> createState() => _DesktopSearchFieldState();
}

class _DesktopSearchFieldState extends State<_DesktopSearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    final query = _controller.text.trim().toLowerCase();
    if (query.isEmpty) return;

    final targets = <({String label, String route})>[
      for (var index = 0; index < BrandBottomNavigation._destinations.length; index++)
        (
          label: BrandBottomNavigation._destinations[index].label,
          route: BrandBottomNavigation.locationFor(index),
        ),
      for (final item in _desktopFeatureItems)
        if (item.route != null) (label: item.title, route: item.route!),
    ];

    for (final target in targets) {
      if (target.label.toLowerCase().contains(query)) {
        context.push(target.route);
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('কোনো মিল পাওয়া যায়নি।')),
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 42,
        child: TextField(
          controller: _controller,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: 'Search',
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            suffixIcon: IconButton(
              tooltip: 'Search',
              onPressed: _search,
              icon: const Icon(Icons.search, color: Color(0xFF172326)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: const BorderSide(color: Color(0xFFD4DAD9)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: const BorderSide(color: AppConstants.primary),
            ),
          ),
        ),
      );
}

class BrandBottomNavigation extends ConsumerWidget {
  const BrandBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.isPersistent = false,
    this.allowSelectedTap = false,
    this.desktopRail = false,
    this.desktopExpanded = true,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool isPersistent;
  final bool allowSelectedTap;
  final bool desktopRail;
  final bool desktopExpanded;

  static const _destinations = [
    _FooterDestination(FontAwesomeIcons.house, 'হোম'),
    _FooterDestination(FontAwesomeIcons.bookOpen, 'বই'),
    _FooterDestination(FontAwesomeIcons.rectangleList, 'প্রস্তুতি'),
    _FooterDestination(FontAwesomeIcons.filePen, 'রুটিন'),
    _FooterDestination(FontAwesomeIcons.user, 'প্রোফাইল'),
    _FooterDestination(FontAwesomeIcons.wandMagicSparkles, 'Bidwaan AI'),
  ];

  static String locationFor(int index) => switch (index) {
        0 => '/',
        1 => '/books',
        2 => '/preparation',
        3 => '/routine',
        4 => '/profile',
        5 => '/biddyan-ai',
        _ => '/',
      };

  static void navigate(BuildContext context, int index) {
    context.push(locationFor(index));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(
      authNotifierProvider.select((state) => state.user?.role == 'admin'),
    );
    if (PersistentFooterScope.isActive(context) && !isPersistent) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = desktopRail || constraints.maxWidth >= 1024;
        final showExpandedContent =
            desktopExpanded && constraints.maxWidth >= 180;

        if (isDesktop) {
          final isAdminRoute =
            _safeRouterPath(context).startsWith('/admin');
          return SafeArea(
            top: false,
            child: Container(
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(right: BorderSide(color: Color(0xFFE2EAE8))),
              ),
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 52,
                    child: Builder(
                      builder: (context) {
                        final sidebar = DesktopSidebarScope.maybeOf(context);
                        final expanded =
                            (sidebar?.isExpanded ?? desktopExpanded) &&
                                constraints.maxWidth >= 180;
                        return Tooltip(
                          message: expanded
                              ? 'সাইডবার বন্ধ করুন'
                              : 'সাইডবার খুলুন',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: sidebar?.onToggle,
                            child: SizedBox(
                              height: 48,
                              child: Row(
                                mainAxisAlignment: expanded
                                    ? MainAxisAlignment.spaceBetween
                                    : MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.menu,
                                      color: AppConstants.primary),
                                  Icon(
                                    expanded
                                        ? Icons.keyboard_double_arrow_left
                                        : Icons.keyboard_double_arrow_right,
                                    size: 19,
                                    color: AppConstants.primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context)
                          .copyWith(scrollbars: false),
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          for (var index = 0;
                              index < _destinations.length;
                              index++) ...[
                            _DesktopNavigationItem(
                              destination: _destinations[index],
                                selected: selectedIndex == index &&
                                  !(index == 0 && isAdminRoute),
                              expanded: showExpandedContent,
                              onTap:
                                  selectedIndex == index && !allowSelectedTap
                                      ? null
                                      : () => onSelected(index),
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (isAdmin) ...[
                            _DesktopNavigationItem(
                              destination: const _FooterDestination(
                                Icons.admin_panel_settings_outlined,
                                'Admin Panel',
                              ),
                              selected: isAdminRoute,
                              expanded: showExpandedContent,
                              onTap: () => context.go('/admin'),
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (showExpandedContent) ...[
                            const Padding(
                              padding: EdgeInsets.fromLTRB(12, 10, 8, 8),
                              child: Divider(height: 1),
                            ),
                            const _DesktopSectionLabel('অ্যাকাউন্ট'),
                            for (final item in _desktopAccountItems)
                              _DesktopDetailItem(item: item),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(12, 10, 8, 8),
                              child: Divider(height: 1),
                            ),
                            const _DesktopSectionLabel('শেখা ও প্রস্তুতি'),
                            for (final item in _desktopFeatureItems)
                              _DesktopDetailItem(item: item),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(12, 10, 8, 8),
                              child: Divider(height: 1),
                            ),
                            const _DesktopSectionLabel('সহায়তা ও তথ্য'),
                            for (final item in _desktopSupportItems)
                              _DesktopDetailItem(item: item),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE5ECEB))),
              boxShadow: [
                BoxShadow(
                  color: Color(0x0A00343A),
                  blurRadius: 12,
                  offset: Offset(0, -3),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(5, 2, 5, 2),
            child: Row(
              children: [
                for (var index = 0; index < _destinations.length; index++)
                  Expanded(
                    child: _FooterNavigationItem(
                      destination: _destinations[index],
                      selected: selectedIndex == index,
                      onTap: selectedIndex == index && !allowSelectedTap
                          ? null
                          : () => onSelected(index),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FooterDestination {
  const _FooterDestination(this.icon, this.label);

  final IconData icon;
  final String label;
}

const _desktopFeatureItems = <_DesktopMenuItemData>[
  _DesktopMenuItemData(Icons.work_history_outlined, 'চাকরির বিজ্ঞপ্তি',
      '/publications?type=job'),
  _DesktopMenuItemData(
      Icons.record_voice_over_outlined, 'রিয়েল ভাইভা', '/vivas'),
  _DesktopMenuItemData(Icons.groups_outlined, 'এক্সাম ব্যাচ', '/exam-batches'),
  _DesktopMenuItemData(Icons.calendar_month_outlined, 'এক্সাম ক্যালেন্ডার',
      '/exam-calendar'),
  _DesktopMenuItemData(Icons.menu_book_outlined, 'সেলফ স্টাডি & প্রশ্নব্যাংক',
      '/preparation'),
  _DesktopMenuItemData(Icons.auto_fix_high_outlined, 'Make Dynamic Exam',
      '/subject-catalog?create=1'),
  _DesktopMenuItemData(Icons.play_circle_outline, 'ভিডিও কোর্স', '/courses'),
  _DesktopMenuItemData(Icons.campaign_outlined, 'প্রকাশনা ও ফলাফল',
      '/publications'),
  _DesktopMenuItemData(Icons.forum_outlined, 'Group Study', null),
];

const _desktopAccountItems = <_DesktopMenuItemData>[
  _DesktopMenuItemData(
    Icons.person_add_alt_1_outlined, 'Sign up / Login', '/account'),
  _DesktopMenuItemData(
    Icons.settings_outlined, 'প্রোফাইল সেটিংস', '/profile/settings'),
  _DesktopMenuItemData(Icons.person_add_alt_1, 'বন্ধুকে আমন্ত্রণ', null,
    invite: true),
];

const _desktopSupportItems = <_DesktopMenuItemData>[
  _DesktopMenuItemData(Icons.support_agent_outlined, 'Contact Support', null),
  _DesktopMenuItemData(Icons.info_outline, 'About Us', null),
  _DesktopMenuItemData(
      Icons.fact_check_outlined, 'Terms & Conditions', null),
  _DesktopMenuItemData(Icons.help_outline, 'FAQs', null),
  _DesktopMenuItemData(Icons.privacy_tip_outlined, 'Privacy Policy', null),
  _DesktopMenuItemData(Icons.gpp_good_outlined, 'Disclaimer', null),
];

class _DesktopMenuItemData {
  const _DesktopMenuItemData(this.icon, this.title, this.route,
      {this.invite = false});

  final IconData icon;
  final String title;
  final String? route;
  final bool invite;
}

class _DesktopSectionLabel extends StatelessWidget {
  const _DesktopSectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 6),
        child: Text(
          title,
          style: const TextStyle(
            color: AppConstants.mutedText,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _DesktopDetailItem extends StatelessWidget {
  const _DesktopDetailItem({required this.item});

  final _DesktopMenuItemData item;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: item.title,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            if (item.invite) {
              await Clipboard.setData(
                ClipboardData(
                  text: Uri.base
                      .replace(path: '/', query: null, fragment: null)
                      .toString(),
                ),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invite link কপি হয়েছে।')),
              );
              return;
            }
            if (item.route != null) {
              context.push(item.route!);
              return;
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${item.title} শীঘ্রই যুক্ত হবে।')),
            );
          },
          child: SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(item.icon, size: 18, color: const Color(0xFF5E6F73)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF5E6F73),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (item.route != null)
                    const Icon(Icons.chevron_right,
                        size: 17, color: Color(0xFF829093)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _FooterNavigationItem extends StatelessWidget {
  const _FooterNavigationItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _FooterDestination destination;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: destination.label,
        child: Tooltip(
          message: destination.label,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 50,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    curve: Curves.easeOutCubic,
                    width: selected ? 42 : 38,
                    height: 25,
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFDDECEB)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: FaIcon(
                      destination.icon,
                      size: 17,
                      color: selected
                          ? AppConstants.primary
                          : const Color(0xFF607477),
                    ),
                  ),
                  const SizedBox(height: 1),
                  SizedBox(
                    height: 12,
                    child: selected
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              destination.label,
                              maxLines: 1,
                              style: const TextStyle(
                                color: AppConstants.primary,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _DesktopNavigationItem extends StatelessWidget {
  const _DesktopNavigationItem({
    required this.destination,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final _FooterDestination destination;
  final bool selected;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: destination.label,
        child: Tooltip(
          message: destination.label,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              width: expanded ? double.infinity : 52,
              height: 48,
              padding: EdgeInsets.symmetric(horizontal: expanded ? 14 : 0),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFDDECEB) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      selected ? const Color(0xFFBFE5EA) : Colors.transparent,
                  width: 1,
                ),
              ),
              alignment: expanded ? Alignment.centerLeft : Alignment.center,
              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  FaIcon(
                    destination.icon,
                    size: 18,
                    color: selected
                        ? AppConstants.primary
                        : const Color(0xFF5E6F73),
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected
                              ? AppConstants.primary
                              : const Color(0xFF5E6F73),
                          fontSize: 14,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}
