import 'package:flutter/material.dart';

import '../data/district_repository.dart';
import '../models/district.dart';
import '../theme/app_theme.dart';
import '../utils/bn.dart';
import '../widgets/bd_map.dart';
import '../widgets/district_sheet.dart';

/// মূল স্ক্রিন: উপরে সার্চ + বিভাগ ফিল্টার, বাঁয়ে ম্যাপ, ডানে/নিচে জেলার তথ্য।
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = DistrictRepository();
  final _mapKey = GlobalKey<BdMapState>();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _searchKey = GlobalKey();
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;

  DistrictsData? _data;
  String? _error;

  String? _selectedId;
  String? _division;
  List<District> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(_onSearch);
  }

  @override
  void dispose() {
    _hideOverlay();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await _repo.load();
      if (!mounted) return;
      setState(() => _data = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  void _onSearch() {
    final q = _searchCtrl.text.trim();
    final data = _data;
    if (data == null) return;
    setState(() {
      _suggestions = q.isEmpty
          ? const []
          : data.districts.where((d) => d.matches(q)).take(7).toList();
    });
    _syncOverlay();
  }

  void _hideOverlay() {
    _entry?.remove();
    _entry = null;
  }

  /// সার্চ-সাজেশন ফিল্ডের নিচে ভাসমান (overlay) তালিকা দেখাই — ম্যাপ সরে না
  void _syncOverlay() {
    if (_suggestions.isEmpty) {
      _hideOverlay();
      return;
    }
    if (_entry == null) {
      _entry = OverlayEntry(builder: _buildSuggestionOverlay);
      Overlay.of(context).insert(_entry!);
    } else {
      _entry!.remove();
      _entry = OverlayEntry(builder: _buildSuggestionOverlay);
      Overlay.of(context).insert(_entry!);
    }
  }

  Widget _buildSuggestionOverlay(BuildContext ctx) {
    final box = _searchKey.currentContext?.findRenderObject() as RenderBox?;
    final width = box?.size.width ?? 320;
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        offset: Offset(0, (box?.size.height ?? 48) + 6),
        child: Material(
          color: Colors.transparent,
          child: SizedBox(
            width: width,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 300),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x3309281E),
                      blurRadius: 22,
                      offset: Offset(0, 10)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: Color(0xFFF1F4F2)),
                itemBuilder: (context, i) {
                  final d = _suggestions[i];
                  return ListTile(
                    dense: true,
                    onTap: () => _pick(d),
                    title: Text.rich(TextSpan(children: [
                      TextSpan(
                        text: d.nameBn,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink),
                      ),
                      TextSpan(
                        text: '  ${d.nameEn}',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.muted),
                      ),
                    ])),
                    trailing: Text(d.division,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.muted)),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pick(District d) async {
    _searchFocus.unfocus();
    _hideOverlay();
    _searchCtrl.clear();
    setState(() {
      _selectedId = d.id;
      _suggestions = const [];
    });
    if (MediaQuery.sizeOf(context).width < 900) {
      await _openSheet(d);
      if (mounted) {
        setState(() {
          _selectedId = null;
          _suggestions = const [];
        });
      }
    }
  }

  Future<void> _openSheet(District d) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) {
        final data = _data!;
        return DraggableScrollableSheet(
          initialChildSize: 0.8,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx2, controller) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9E4DD),
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  Expanded(
                    child: DistrictSheet(
                      data: data,
                      district: d,
                      scrollController: controller,
                      onClose: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('ডেটা লোড করা যায়নি: $_error',
                textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final data = _data;
    if (data == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.green)),
      );
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final selected = data.byId(_selectedId);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(
              data: data,
              controller: _searchCtrl,
              focusNode: _searchFocus,
              link: _link,
              searchFieldKey: _searchKey,
              wide: wide,
            ),
            _DivisionBar(
              divisions: data.divisions,
              counts: _counts(data),
              active: _division,
              onChanged: (v) => setState(() => _division = v),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _mapCard(data)),
                    if (wide) ...[
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 400,
                        child: _panelCard(data, selected),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!wide) const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Map<String, int> _counts(DistrictsData data) {
    final m = <String, int>{};
    for (final d in data.districts) {
      m[d.division] = (m[d.division] ?? 0) + 1;
    }
    return m;
  }

  Widget _mapCard(DistrictsData data) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1409281E), blurRadius: 22, offset: Offset(0, 6)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.red,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: Color(0x33D7263D),
                          blurRadius: 0,
                          spreadRadius: 4)
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'মানচিত্র — যে কোনো জেলায় ট্যাপ করুন',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
                _ZoomBtn(
                    icon: Icons.add,
                    onTap: () => _mapKey.currentState?.zoomBy(1.35),
                    tip: 'জুম ইন'),
                const SizedBox(width: 6),
                _ZoomBtn(
                    icon: Icons.remove,
                    onTap: () => _mapKey.currentState?.zoomBy(1 / 1.35),
                    tip: 'জুম আউট'),
                const SizedBox(width: 6),
                _ZoomBtn(
                    icon: Icons.center_focus_strong_outlined,
                    onTap: () => _mapKey.currentState?.resetZoom(),
                    tip: 'রিসেট'),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.line),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: BdMap(
                key: _mapKey,
                data: data,
                selectedId: _selectedId,
                activeDivision: _division,
                onSelect: _pick,
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: const BoxDecoration(
              color: Color(0xFFFCFDFC),
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: MapLegend(
              divisionCounts: _counts(data),
              active: _division,
              onPick: (v) =>
                  setState(() => _division = _division == v ? null : v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelCard(DistrictsData data, District? selected) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1409281E), blurRadius: 22, offset: Offset(0, 6)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: selected == null
          ? _EmptyPanel(data: data, onPick: _pick)
          : DistrictSheet(
              data: data,
              district: selected,
              onClose: () => setState(() => _selectedId = null),
            ),
    );
  }
}

/* ------------------------------------------------------------------ */
/* header                                                              */
/* ------------------------------------------------------------------ */

class _Header extends StatelessWidget {
  const _Header({
    required this.data,
    required this.controller,
    required this.focusNode,
    required this.link,
    required this.searchFieldKey,
    required this.wide,
  });

  final DistrictsData data;
  final TextEditingController controller;
  final FocusNode focusNode;
  final LayerLink link;
  final GlobalKey searchFieldKey;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final totalPop =
        data.districts.fold<int>(0, (a, d) => a + (d.population ?? 0));
    final totalArea =
        data.districts.fold<double>(0, (a, d) => a + (d.area ?? 0));

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A3D2C), Color(0xFF0B6B4F), Color(0xFF12855F)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // প্রতীক
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Container(
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      color: AppColors.red,
                      shape: BoxShape.circle,
                      border:
                          Border.all(color: const Color(0xFF0B6B4F), width: 4),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'বাংলাদেশ জেলা ম্যাপ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '৬৪ জেলার সাধারণ জ্ঞান ও তথ্যভাণ্ডার • বাংলা উইকিপিডিয়া',
                        style:
                            TextStyle(color: Color(0xCCFFFFFF), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (wide) ...[
                  const _HeadStat(value: '৬৪', label: 'জেলা'),
                  const SizedBox(width: 16),
                  const _HeadStat(value: '৮', label: 'বিভাগ'),
                  const SizedBox(width: 16),
                  _HeadStat(value: fmtInt(totalPop), label: 'মোট জনসংখ্যা'),
                  const SizedBox(width: 16),
                  _HeadStat(value: fmtInt(totalArea), label: 'বর্গ কিমি'),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 12),
            // সার্চ (+ ভাসমান সাজেশন overlay)
            CompositedTransformTarget(
              link: link,
              child: Column(
                children: [
                  TextField(
                    key: searchFieldKey,
                    controller: controller,
                    focusNode: focusNode,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 14.5),
                    decoration: InputDecoration(
                      hintText: 'জেলার নাম লিখুন… (যেমন: বগুড়া / Bogura)',
                      prefixIcon: const Icon(Icons.search,
                          size: 20, color: AppColors.inkSoft),
                      suffixIcon: controller.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: controller.clear,
                              tooltip: 'মুছুন',
                            ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeadStat extends StatelessWidget {
  const _HeadStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16.5,
                fontWeight: FontWeight.w700)),
        Text(label,
            style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 10.5)),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */
/* বিভাগ ফিল্টার                                                       */
/* ------------------------------------------------------------------ */

class _DivisionBar extends StatelessWidget {
  const _DivisionBar({
    required this.divisions,
    required this.counts,
    required this.active,
    required this.onChanged,
  });

  final List<String> divisions;
  final Map<String, int> counts;
  final String? active;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.paper,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 0),
      child: SizedBox(
        height: 34,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            const Padding(
              padding: EdgeInsets.only(right: 4, top: 7),
              child: Text('বিভাগ:',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ),
            _Chip(
              label: 'সব জেলা',
              count: 64,
              selected: active == null,
              onTap: () => onChanged(null),
            ),
            ...divisions.map((div) {
              return _Chip(
                label: div.replaceAll(' বিভাগ', ''),
                count: counts[div] ?? 0,
                color: AppColors.light(div),
                selected: active == div,
                onTap: () => onChanged(active == div ? null : div),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.greenDark : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
                color: selected ? AppColors.greenDark : AppColors.line),
          ),
          child: Row(
            children: [
              if (color != null) ...[
                Container(
                  width: 9,
                  height: 9,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: selected ? Colors.white : AppColors.inkSoft,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                toBn(count),
                style: TextStyle(
                  fontSize: 11.5,
                  color: selected ? Colors.white70 : AppColors.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/* খালি প্যানেল                                                         */
/* ------------------------------------------------------------------ */

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.data, required this.onPick});
  final DistrictsData data;
  final ValueChanged<District> onPick;

  @override
  Widget build(BuildContext context) {
    final totalUpazila =
        data.districts.fold<int>(0, (a, d) => a + (d.upazilaCount ?? 0));
    final picks = <(String, String)>[
      ('Dhaka', 'রাজধানী'),
      ('Chittagong', 'বন্দরনগরী'),
      ("Cox's Bazar", 'সমুদ্রসৈকত'),
      ('Bogra', 'মহাস্থানগড়'),
      ('Bandarban', 'পাহাড়'),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      children: [
        const Text('একটি জেলা বেছে নিন 👆',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text(
          'মানচিত্রে যেকোনো জেলায় ট্যাপ করুন — সেই জেলার পরিচিতি, আয়তন, জনসংখ্যা, সাক্ষরতা, '
          'উপজেলা তালিকা, দর্শনীয় স্থান, উল্লেখযোগ্য ব্যক্তিত্ব, নদ-নদী ও ইতিহাস একসাথে দেখতে পাবেন।',
          style:
              TextStyle(fontSize: 13.5, height: 1.8, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 16),
        const Row(children: [
          Expanded(child: _TotBox(value: '৬৪', label: 'জেলা')),
          SizedBox(width: 10),
          Expanded(child: _TotBox(value: '৮', label: 'বিভাগ')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: _TotBox(
                  value: toBn(totalUpazila), label: 'উপজেলা (তালিকাভুক্ত)')),
          const SizedBox(width: 10),
          const Expanded(child: _TotBox(value: '১,৪৭,৫৭০', label: 'বর্গ কিমি')),
        ]),
        const SizedBox(height: 20),
        const Text('এক ট্যাপে দেখুন',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.muted)),
        const SizedBox(height: 8),
        ...picks.map((p) {
          final d = data.byId(p.$1);
          if (d == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => onPick(d),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.line),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.greenSoft,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(p.$2,
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.greenDark)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.nameBn,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700)),
                          Text('${d.division} · ${fmtDec(d.area)} বর্গ কিমি',
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        size: 18, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _TotBox extends StatelessWidget {
  const _TotBox({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFDFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD8E3DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.greenDark)),
          Text(label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _ZoomBtn extends StatelessWidget {
  const _ZoomBtn({required this.icon, required this.onTap, required this.tip});
  final IconData icon;
  final VoidCallback onTap;
  final String tip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: AppColors.inkSoft),
        ),
      ),
    );
  }
}
