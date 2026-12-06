import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/district.dart';
import '../theme/app_theme.dart';
import '../utils/bn.dart';
import '../../widgets/learning_inline_ad_banner.dart';
import 'bd_map.dart';

/// একটি জেলার বিস্তারিত তথ্যপ্যানেল (ওয়েব ডেমোর ডান পাশের কার্ডের সমতুল্য)।
///
/// মোবাইলে এটি bottom sheet হিসেবে খোলে, বড় স্ক্রিনে পাশে স্থির থাকে।
class DistrictSheet extends StatefulWidget {
  const DistrictSheet({
    super.key,
    required this.data,
    required this.district,
    this.scrollController,
    this.onClose,
  });

  final DistrictsData data;
  final District district;
  final ScrollController? scrollController;
  final VoidCallback? onClose;

  @override
  State<DistrictSheet> createState() => _DistrictSheetState();
}

class _DistrictSheetState extends State<DistrictSheet> {
  bool _historyOpen = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.district;
    final accent = AppColors.dark(d.division);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------- হেডার ----------
        Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(22, 20, 18, 16),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${d.nameBn} জেলা',
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${d.nameEn} District',
                                style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _Badge(text: d.division, color: accent, filled: true),
                                  const _Badge(text: 'প্রশাসনিক অঞ্চল'),
                                  _Badge(text: '${toBn(d.upazilaCount ?? d.upazilas.length)} উপজেলা'),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        MiniMap(data: widget.data, district: d),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 5, color: accent),
                  ),
                  if (widget.onClose != null)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: IconButton(
                        onPressed: widget.onClose,
                        icon: const Icon(Icons.close, size: 19),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.line),
                          minimumSize: const Size(34, 34),
                        ),
                        tooltip: 'বন্ধ করুন',
                      ),
                    ),
                ],
              ),

        const LearningInlineAdBanner(),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: EdgeInsets.zero,
            clipBehavior: Clip.none,
            children: [
              // ---------- পরিসংখ্যান ----------
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                child: LayoutBuilder(builder: (context, c) {
                  final w = (c.maxWidth - 9) / 2;
                  final stats = <Widget>[
                    _Stat(icon: Icons.crop_square, k: 'আয়তন', v: fmtDec(d.area), unit: 'বর্গ কিমি', width: w),
                    _Stat(
                        icon: Icons.groups_2_outlined,
                        k: 'জনসংখ্যা',
                        v: fmtInt(d.population),
                        unit: 'জন (${toBn(d.popYear)})',
                        width: w),
                    _Stat(
                        icon: Icons.blur_on,
                        k: 'ঘনত্ব',
                        v: fmtInt(d.density),
                        unit: 'জন/বর্গ কিমি',
                        width: w),
                    _Stat(icon: Icons.school_outlined, k: 'সাক্ষরতা', v: fmtDec(d.literacy), unit: '%', width: w),
                    _Stat(icon: Icons.account_balance_outlined, k: 'উপজেলা', v: toBn(d.upazilaCount), unit: 'টি', width: w),
                    _Stat(icon: Icons.how_to_vote_outlined, k: 'সংসদীয় আসন', v: toBn(d.seats), unit: 'টি', width: w),
                  ];
                  return Wrap(spacing: 9, runSpacing: 9, children: stats);
                }),
              ),

              // ---------- পরিচিতি ----------
              if (d.extract.isNotEmpty)
                _Section(
                  icon: Icons.info_outline,
                  title: 'পরিচিতি',
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF7FAF8),
                      border: Border(left: BorderSide(color: Color(0xFFBFE0CF), width: 3)),
                      borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
                    ),
                    child: Text(
                      d.extract,
                      style: const TextStyle(fontSize: 14, height: 1.85, color: Color(0xFF1D2F28)),
                    ),
                  ),
                ),

              // ---------- উপজেলা ----------
              if (d.upazilas.isNotEmpty)
                _Section(
                  icon: Icons.map_outlined,
                  title: 'উপজেলাসমূহ (${toBn(d.upazilas.length)}টি)',
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: d.upazilas.map((u) => _Pill(text: u)).toList(),
                  ),
                ),

              // ---------- দর্শনীয় স্থান ----------
              if (d.spots.isNotEmpty)
                _Section(
                  icon: Icons.place_outlined,
                  title: 'দর্শনীয় স্থান',
                  child: Column(
                    children: d.spots
                        .map((s) => _Bullet(icon: Icons.place_outlined, text: s))
                        .toList(),
                  ),
                ),

              // ---------- উল্লেখযোগ্য ব্যক্তিত্ব ----------
              if (d.people.isNotEmpty)
                _Section(
                  icon: Icons.person_outline,
                  title: 'উল্লেখযোগ্য ব্যক্তিত্ব',
                  child: Column(
                    children: d.people
                        .map((s) => _Bullet(icon: Icons.person_outline, text: s))
                        .toList(),
                  ),
                ),

              // ---------- নদ-নদী ----------
              if (d.rivers.isNotEmpty)
                _Section(
                  icon: Icons.water_outlined,
                  title: 'নদ-নদী',
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: d.rivers.map((r) => _Pill(text: r, soft: true)).toList(),
                  ),
                ),

              // ---------- ইতিহাস ----------
              if (d.history.isNotEmpty)
                _Section(
                  icon: Icons.history,
                  title: 'ইতিহাস',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        alignment: Alignment.topCenter,
                        child: Text(
                          d.history,
                          maxLines: _historyOpen ? null : 4,
                          overflow: _historyOpen ? TextOverflow.visible : TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.6, height: 1.85, color: Color(0xFF243A31)),
                        ),
                      ),
                      if (d.history.length > 180)
                        TextButton(
                          onPressed: () => setState(() => _historyOpen = !_historyOpen),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.only(top: 6),
                            minimumSize: const Size(0, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            _historyOpen ? 'সংক্ষেপ করুন ↑' : 'আরও পড়ুন ↓',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),

              const SizedBox(height: 8),
            ],
          ),
        ),

        // ---------- নিচের বাটন ----------
        Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                FilledButton.icon(
                  onPressed: d.url.isEmpty
                      ? null
                      : () => launchUrl(Uri.parse(d.url), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('উইকিপিডিয়ায় পুরো নিবন্ধ', style: TextStyle(fontSize: 12.5)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.greenDark,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const Spacer(),
                const Text('সূত্র: বাংলা উইকিপিডিয়া',
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, this.color, this.filled = false});
  final String text;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? (color ?? AppColors.green) : const Color(0xFFF1F5F2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: filled ? Colors.transparent : const Color(0xFFE6ECE8)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: filled ? Colors.white : AppColors.inkSoft,
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.k,
    required this.v,
    required this.width,
    this.unit,
  });

  final IconData icon;
  final String k;
  final String v;
  final String? unit;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFDFC),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: AppColors.muted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(k,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ),
            ],
          ),
          const SizedBox(height: 3),
          RichText(
            text: TextSpan(children: [
              TextSpan(
                text: v,
                style: const TextStyle(
                    fontSize: 16.5, fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
              if (unit != null && v != '—')
                TextSpan(
                  text: ' $unit',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.muted),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.child});
  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppColors.greenDark),
              const SizedBox(width: 7),
              Text(title,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.greenDark)),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.soft = false});
  final String text;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: soft ? const Color(0xFFF7F6F1) : const Color(0xFFEEF5F1),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: soft ? const Color(0xFFECE8DA) : const Color(0xFFDCEBE2)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.8,
          color: soft ? const Color(0xFF4A4630) : const Color(0xFF123F2F),
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3, right: 8),
            child: Icon(icon, size: 13, color: AppColors.muted),
          ),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 13.6, height: 1.6, color: Color(0xFF1D2F28))),
          ),
        ],
      ),
    );
  }
}
