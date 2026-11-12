import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';
import 'home_sections.dart';

/// Home Dashboard — package banner, exam categories, study section and
/// navigation drawer. Responsive across Flutter Web and mobile.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _categories = <({String title, IconData icon})>[
    (title: 'BCS প্রস্তুতি', icon: Icons.school),
    (title: 'SSC', icon: Icons.school),
    (title: 'HSC', icon: Icons.account_balance),
    (title: 'Varsity', icon: Icons.school),
    (title: 'Medical', icon: Icons.account_balance),
    (title: 'Engineering', icon: Icons.school),
    (title: 'Science & Technology', icon: Icons.badge),
    (title: 'Agriculture', icon: Icons.account_balance),
    (title: 'ব্যাংক জব', icon: Icons.account_balance),
    (title: 'সরকারি চাকরি', icon: Icons.work),
    (title: 'প্রাইমারি', icon: Icons.child_care),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final examsAsync = ref.watch(examsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bidwaan'),
        actions: [
          if (authState.isLoggedIn)
            IconButton(
              tooltip: 'লগআউট',
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authNotifierProvider.notifier).logout(),
            ),
        ],
      ),
      drawer: const _AppDrawer(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const _PackageBanner(),
              const SizedBox(height: 24),
              const PublicationHighlights(),
              const SizedBox(height: 24),
              const _SectionHeader(title: 'সাম্প্রতিক পরীক্ষা'),
              const SizedBox(height: 12),
              examsAsync.when(
                data: (exams) => ExamList(exams: exams),
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => ErrorCard(message: error.toString()),
              ),
              const SizedBox(height: 24),
              const _SectionHeader(title: 'Question Bank'),
              const SizedBox(height: 12),
              FutureBuilder<List<TopicNode>>(
                future: TopicService(apiClient).getTree(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final categories = snapshot.data ?? const <TopicNode>[];
                  if (categories.isEmpty) {
                    return const Text(
                        'এখনো কোনো question bank category যোগ করা হয়নি।');
                  }
                  return _CategoryGrid(
                    categories: [
                      for (final category in categories)
                        (
                          title: category.name,
                          icon: _categoryIcon(category.name)
                        ),
                    ],
                    onCategoryTap: (category) => context.push(
                      '/subject-catalog?category=${Uri.encodeComponent(category)}',
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              const _SectionHeader(title: 'Study & Subject Care'),
              const SizedBox(height: 12),
              _CategoryGrid(
                categories: _categories,
                onCategoryTap: (category) => context.push(
                  '/subject-catalog?category=${Uri.encodeComponent(category)}',
                ),
              ),
              const SizedBox(height: 24),
              const _SectionHeader(title: 'স্টাডি সেকশন'),
              const SizedBox(height: 12),
              StudySection(
                onStudyTap: (subject) => _showSectionMessage(
                  context,
                  subject,
                  'এই বিষয়ের স্টাডি কনটেন্ট খুব শীঘ্রই যুক্ত হবে।',
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class PublicationHighlights extends StatelessWidget {
  const PublicationHighlights({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        title: 'চাকরির বিজ্ঞপ্তি',
        type: 'job',
        detail: 'নিয়োগ, যোগ্যতা ও আবেদনের সময়সীমা',
        icon: Icons.work_history_outlined,
        accent: Color(0xFFB65338),
        surface: Color(0xFFFBF0EC),
      ),
      (
        title: 'পরীক্ষার রুটিন',
        type: 'routine',
        detail: 'পরীক্ষার তারিখ ও সময়সূচি',
        icon: Icons.calendar_month_outlined,
        accent: Color(0xFF287783),
        surface: Color(0xFFECF5F5),
      ),
      (
        title: 'ফলাফল',
        type: 'result',
        detail: 'প্রকাশিত পরীক্ষার ফলাফল',
        icon: Icons.fact_check_outlined,
        accent: Color(0xFF567348),
        surface: Color(0xFFF0F4EC),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        const columns = 3;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DashboardSectionTitle(
              title: 'চাকরি, রুটিন ও ফলাফল',
              actionLabel: 'সব প্রকাশনা',
              onAction: () => context.push('/publications'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final item in items)
                  SizedBox(
                    width: width,
                    height: compact ? 116 : 148,
                    child: Material(
                      color: item.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => context.push(
                          '/publications?type=${item.type}',
                        ),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: EdgeInsets.all(compact ? 10 : 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(item.icon, color: item.accent, size: compact ? 19 : 22),
                                  const Spacer(),
                                  Icon(
                                    Icons.north_east,
                                    color: item.accent,
                                    size: compact ? 15 : 18,
                                  ),
                                ],
                              ),
                              if (compact)
                                const SizedBox(height: 8)
                              else
                                const Spacer(),
                              Text(
                                item.title,
                                maxLines: compact ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: item.accent,
                                  fontWeight: FontWeight.w800,
                                  fontSize: compact ? 12 : 16,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.detail,
                                maxLines: compact ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppConstants.mutedText,
                                  fontSize: compact ? 9 : 12,
                                  height: 1.15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class DashboardSectionTitle extends StatelessWidget {
  const DashboardSectionTitle({
    super.key,
    required this.title,
    this.backgroundColor = AppConstants.primary,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final Color backgroundColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2200343A),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: SizedBox(
          height: 32,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: onAction == null ? 8 : 44),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: title.length > 18 ? 16 : 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onAction != null)
                Positioned(
                  right: 0,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: actionLabel ?? 'সব দেখুন',
                      onPressed: onAction,
                      color: Colors.white,
                      icon: const Icon(Icons.arrow_forward, size: 20),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

IconData _categoryIcon(String name) {
  final value = name.toLowerCase();
  if (value.contains('medical')) return Icons.local_hospital;
  if (value.contains('engineering')) return Icons.settings;
  if (value.contains('bank')) return Icons.account_balance;
  if (value.contains('job') || value.contains('চাকরি')) return Icons.work;
  if (value.contains('agri')) return Icons.eco;
  if (value.contains('school') ||
      value.contains('ssc') ||
      value.contains('hsc')) {
    return Icons.school;
  }
  return Icons.menu_book;
}

void _showSectionMessage(
  BuildContext context,
  String title,
  String message,
) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('ঠিক আছে'),
        ),
      ],
    ),
  );
}

/// Recent exams fetched from `GET /api/v1/exams`.
final examsProvider = FutureProvider<List<Exam>>((ref) async {
  return ExamService(apiClient).list();
});

class _AppDrawer extends StatelessWidget {
  const _AppDrawer();

  @override
  Widget build(BuildContext context) {
    return NavigationDrawer(
      selectedIndex: 0,
      onDestinationSelected: (index) {
        Navigator.of(context).pop();
        if (index == 1) {
          context.push('/biddyan-ai');
        } else if (index == 5) {
          context.push('/admin');
        } else if (index > 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('এই সেকশনটি খুব শীঘ্রই যুক্ত হবে।')),
          );
        }
      },
      children: const <Widget>[
        NavigationDrawerDestination(
          icon: Icon(Icons.home),
          label: Text('হোম'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.auto_awesome),
          label: Text('Bidwaan AI'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.school),
          label: Text('পরীক্ষা'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.menu_book),
          label: Text('স্টাডি'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.bar_chart),
          label: Text('রেজাল্ট'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.settings),
          label: Text('অ্যাডমিন'),
        ),
      ],
    );
  }
}

class _PackageBanner extends StatelessWidget {
  const _PackageBanner();

  @override
  Widget build(BuildContext context) {
    return Card.filled(
      color: const Color(0xFFEAF4EC),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          final content = [
            const Icon(
              Icons.workspace_premium,
              color: AppConstants.golden,
              size: 32,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'প্রিমিয়াম প্যাকেজ সক্রিয় — সব কোর্সে আনলিমিটেড অ্যাক্সেস',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton(
              onPressed: () => _showSectionMessage(
                context,
                'প্রিমিয়াম প্যাকেজ',
                'আপনার প্রিমিয়াম প্যাকেজ সক্রিয় আছে।',
              ),
              child: const Text('প্যাকেজ দেখুন'),
            ),
          ];

          return Padding(
            padding: const EdgeInsets.all(16),
            child: compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [content[0], content[1], content[2]]),
                      const SizedBox(height: 12),
                      content[3],
                    ],
                  )
                : Row(children: content),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.categories,
    required this.onCategoryTap,
  });

  final List<({String title, IconData icon})> categories;
  final ValueChanged<String> onCategoryTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 360 ? 1 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final category in categories)
              SizedBox(
                width: width,
                height: 108,
                child: _CategoryCard(
                  title: category.title,
                  icon: category.icon,
                  onTap: () => onCategoryTap(category.title),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppConstants.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: Icon(icon, color: AppConstants.primary, size: 24),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_ios,
                  size: 14, color: AppConstants.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}
