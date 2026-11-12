import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/district.dart';
import '../theme/app_theme.dart';
import '../utils/bn.dart';

/// বাংলাদেশের ৬৪ জেলার ইন্টারঅ্যাকটিভ ম্যাপ।
///
/// - যেকোনো জেলায় ট্যাপ করলে [onSelect] কল হয়
/// - পিঞ্চ/স্ক্রল দিয়ে জুম করা যায়, ড্র্যাগ করে সরানো যায়
/// - বিভাগ ফিল্টার দিলে বাকি জেলাগুলো হালকা (dim) হয়ে যায়
class BdMap extends StatefulWidget {
  const BdMap({
    super.key,
    required this.data,
    required this.selectedId,
    required this.onSelect,
    this.activeDivision,
    this.showLabels = true,
  });

  final DistrictsData data;
  final String? selectedId;
  final ValueChanged<District> onSelect;

  /// null হলে সব বিভাগ সক্রিয়
  final String? activeDivision;
  final bool showLabels;

  @override
  State<BdMap> createState() => BdMapState();
}

class BdMapState extends State<BdMap> {
  final TransformationController _tc = TransformationController();

  /// জুম ইন/আউট (ভিউপোর্টের কেন্দ্র ঘিরে)
  void zoomBy(double factor) {
    final size = context.size;
    if (size == null) return;
    final current = _tc.value.getMaxScaleOnAxis();
    final target = (current * factor).clamp(1.0, 6.0);
    if (target == current) return;
    final k = target / current;
    final f = Offset(size.width / 2, size.height / 2);
    final zoomM = Matrix4.identity()
      ..translate(f.dx, f.dy)
      ..scale(k)
      ..translate(-f.dx, -f.dy);
    _tc.value = zoomM * _tc.value;
  }

  /// জুম রিসেট
  void resetZoom() => _tc.value = Matrix4.identity();

  double _scale = 1;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _handleTap(Offset local) {
    // local হলো চাইল্ড (ম্যাপ) কোঅর্ডিনেট; সেটিকে ম্যাপ-স্পেসে ফিরিয়ে আনি
    final p = Offset(local.dx / _scale, local.dy / _scale);
    // ছোট জেলাগুলো সহজে ট্যাপ করার জন্য প্রায়-দূরত্বের ভিত্তিতেও খুঁজি
    District? hit;
    double best = double.infinity;
    for (final d in widget.data.districts) {
      if (d.path.contains(p)) {
        hit = d;
        break;
      }
      final dx = d.cx - p.dx, dy = d.cy - p.dy;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < best) {
        best = dist;
        // ফলব্যাক: খুব কাছের জেলা (ছোট দ্বীপ/নদীপথের জন্য)
        if (dist < 12) hit = d;
      }
    }
    if (hit != null) widget.onSelect(hit);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return LayoutBuilder(
      builder: (context, c) {
        final availW = c.maxWidth;
        final availH = c.maxHeight.isFinite ? c.maxHeight : availW * data.mapHeight / data.mapWidth;
        _scale = math.min(availW / data.mapWidth, availH / data.mapHeight);
        final w = data.mapWidth * _scale;
        final h = data.mapHeight * _scale;

        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: InteractiveViewer(
            transformationController: _tc,
            minScale: 1,
            maxScale: 6,
            panEnabled: true,
            scaleEnabled: true,
            boundaryMargin: const EdgeInsets.all(80),
            child: Center(
              child: SizedBox(
                width: w,
                height: h,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) {
                          // Center+SizedBox এর কারণে offset বাদ দিয়ে হিসাব
                          _handleTap(d.localPosition);
                        },
                        child: CustomPaint(
                          painter: _MapPainter(
                            data: data,
                            scale: _scale,
                            selectedId: widget.selectedId,
                            activeDivision: widget.activeDivision,
                            showLabels: widget.showLabels,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.data,
    required this.scale,
    required this.selectedId,
    required this.activeDivision,
    required this.showLabels,
  });

  final DistrictsData data;
  final double scale;
  final String? selectedId;
  final String? activeDivision;
  final bool showLabels;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);

    // ১) জেলার আকৃতি আঁকি
    for (final d in data.districts) {
      final isSel = d.id == selectedId;
      final isDim = activeDivision != null && d.division != activeDivision && !isSel;
      final fill = isSel ? AppColors.greenDark : AppColors.light(d.division);
      final paint = Paint()
        ..style = PaintingStyle.fill
        ..color = isDim ? fill.withValues(alpha: 0.28) : fill;
      canvas.drawPath(d.path, paint);

      final border = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (isSel ? 1.9 : 0.85) / scale
        ..strokeJoin = StrokeJoin.round
        ..color = isSel
            ? const Color(0xFF06281D)
            : (isDim ? Colors.white.withValues(alpha: 0.55) : Colors.white);
      canvas.drawPath(d.path, border);
    }

    // ২) লেবেল (ছোট জেলা বাদ, ধাক্কা এড়িয়ে)
    if (showLabels) {
      final fontSize = (size.width / 62).clamp(8.0, 12.0);
      final placed = <Rect>[];
      final sorted = [...data.districts]..sort((a, b) => _areaBb(b).compareTo(_areaBb(a)));
      for (final d in sorted) {
        final isSel = d.id == selectedId;
        final bw = d.bbox[2] - d.bbox[0], bh = d.bbox[3] - d.bbox[1];
        final small = math.min(bw, bh) * scale < 20; // পর্দায় খুব ছোট হলে লেবেল নয়
        if (small && !isSel) continue;
        if (activeDivision != null && d.division != activeDivision && !isSel) continue;

        final tp = TextPainter(
          text: TextSpan(
            text: d.nameBn,
            style: TextStyle(
              fontFamily: 'NotoSansBengali',
              fontSize: isSel ? fontSize + 1.5 : fontSize,
              fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
              color: isSel ? const Color(0xFF04301F) : const Color(0xFF12362A).withValues(alpha: 0.85),
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: 180);

        final w = tp.width / scale, h = tp.height / scale;
        var rect = Rect.fromCenter(center: Offset(d.cx, d.cy), width: w + 1, height: h + 0.5);

        if (!isSel) {
          bool ok = false;
          for (final off in const [Offset(0, 0), Offset(0, -9), Offset(0, 9), Offset(-14, 0), Offset(14, 0)]) {
            final r = rect.shift(off);
            if (!placed.any((p) => p.overlaps(r))) {
              rect = r;
              ok = true;
              break;
            }
          }
          if (!ok) continue;
        }
        placed.add(rect);

        tp.paint(canvas, Offset(rect.center.dx - tp.width / (2 * scale), rect.center.dy - tp.height / (2 * scale)));
      }
    }
    canvas.restore();
  }

  double _areaBb(District d) => (d.bbox[2] - d.bbox[0]) * (d.bbox[3] - d.bbox[1]);

  @override
  bool shouldRepaint(covariant _MapPainter old) =>
      old.scale != scale ||
      old.selectedId != selectedId ||
      old.activeDivision != activeDivision ||
      old.showLabels != showLabels ||
      old.data != data;
}

/// ছোট মিনি-ম্যাপ — জেলার অবস্থান দেখানোর জন্য (প্যানেলের হেডারে)
class MiniMap extends StatelessWidget {
  const MiniMap({super.key, required this.data, required this.district, this.size = const Size(104, 118)});

  final DistrictsData data;
  final District district;
  final Size size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size.width,
      height: size.height,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF6FAF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4ECE6)),
      ),
      child: CustomPaint(painter: _MiniMapPainter(data: data, district: district)),
    );
  }
}

class _MiniMapPainter extends CustomPainter {
  _MiniMapPainter({required this.data, required this.district});

  final DistrictsData data;
  final District district;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);

    final b = district.bbox;
    // জেলার চারপাশে একটু প্রসঙ্গ (প্রতিবেশী জেলা) দেখাই
    final minView = math.min(data.mapWidth, data.mapHeight) * 0.42;
    var vw = math.max(b[2] - b[0], minView);
    var vh = math.max(b[3] - b[1], minView);
    // উইজেটের অনুপাত অনুযায়ী ভিউপোর্ট সমন্বয়
    final aspect = size.width / size.height;
    if (vw / vh < aspect) {
      vw = vh * aspect;
    } else {
      vh = vw / aspect;
    }
    final cx = (b[0] + b[2]) / 2, cy = (b[1] + b[3]) / 2;
    final left = cx - vw / 2, top = cy - vh / 2;

    final s = math.min(size.width / vw, size.height / vh);
    final dx = (size.width - vw * s) / 2 - left * s;
    final dy = (size.height - vh * s) / 2 - top * s;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(s);

    final sil = Paint()..color = const Color(0xFFE6EFE9);
    final silLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 / s
      ..color = Colors.white;
    for (final o in data.districts) {
      if (o.id == district.id) continue;
      canvas.drawPath(o.path, sil);
      canvas.drawPath(o.path, silLine);
    }
    canvas.drawPath(district.path, Paint()..color = AppColors.light(district.division));
    canvas.drawPath(
      district.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 60 / s / 10)
        ..color = AppColors.dark(district.division),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiniMapPainter old) => old.district.id != district.id;
}

/// মানচিত্রের নিচের লেজেন্ড
class MapLegend extends StatelessWidget {
  const MapLegend({super.key, required this.divisionCounts, required this.onPick, this.active});

  final Map<String, int> divisionCounts;
  final ValueChanged<String> onPick;
  final String? active;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: divisionCounts.entries.map((e) {
        return InkWell(
          onTap: () => onPick(e.key),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: AppColors.light(e.key),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: Colors.black12),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${e.key} (${toBn(e.value)})',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: active == e.key ? AppColors.ink : AppColors.inkSoft,
                    fontWeight: active == e.key ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
