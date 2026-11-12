import 'dart:ui' show Path;

/// একটি জেলার সম্পূর্ণ তথ্য মডেল।
///
/// ডেটা আসে `assets/data/districts.json` থেকে, যা বাংলা উইকিপিডিয়ার
/// জেলা-নিবন্ধগুলো (তথ্যছক + সারাংশ + তালিকা) থেকে তৈরি করা হয়েছে।
class District {
  final String id;
  final String nameBn;
  final String nameEn;
  final String division;

  final double? area; // বর্গ কিমি
  final int? population;
  final String popYear;
  final double? literacy; // %
  final int? upazilaCount;
  final int? seats;

  final List<String> upazilas;
  final List<String> spots;
  final List<String> people;
  final List<String> rivers;

  final String history;
  final String extract;
  final String url;
  final String? qid;

  /// ম্যাপের জন্য জ্যামিতি — প্রতিটি রিং হলো [x0, y0, x1, y1, ...] (ম্যাপ কোঅর্ডিনেট)।
  final List<List<double>> rings;
  final double cx, cy; // লেবেল বসানোর পয়েন্ট
  final List<double> bbox; // [xMin, yMin, xMax, yMax]
  final double lat, lon;

  District({
    required this.id,
    required this.nameBn,
    required this.nameEn,
    required this.division,
    required this.area,
    required this.population,
    required this.popYear,
    required this.literacy,
    required this.upazilaCount,
    required this.seats,
    required this.upazilas,
    required this.spots,
    required this.people,
    required this.rivers,
    required this.history,
    required this.extract,
    required this.url,
    required this.qid,
    required this.rings,
    required this.cx,
    required this.cy,
    required this.bbox,
    required this.lat,
    required this.lon,
  });

  /// জনসংখ্যার ঘনত্ব (জন / বর্গ কিমি)
  double? get density =>
      (population != null && area != null && area! > 0) ? population! / area! : null;

  static List<String> _strList(dynamic v) =>
      (v as List?)?.map((e) => e.toString()).toList() ?? const [];

  factory District.fromJson(Map<String, dynamic> j) {
    return District(
      id: j['id'] as String,
      nameBn: j['name_bn'] as String,
      nameEn: j['name_en'] as String,
      division: j['division'] as String? ?? '',
      area: (j['area'] as num?)?.toDouble(),
      population: (j['population'] as num?)?.toInt(),
      popYear: j['pop_year']?.toString() ?? '2022',
      literacy: (j['literacy'] as num?)?.toDouble(),
      upazilaCount: (j['upazila_count'] as num?)?.toInt(),
      seats: (j['seats'] as num?)?.toInt(),
      upazilas: _strList(j['upazilas']),
      spots: _strList(j['spots']),
      people: _strList(j['people']),
      rivers: _strList(j['rivers']),
      history: j['history'] as String? ?? '',
      extract: j['extract'] as String? ?? '',
      url: j['url'] as String? ?? '',
      qid: j['qid'] as String?,
      rings: (j['rings'] as List)
          .map((r) => (r as List).map((e) => (e as num).toDouble()).toList())
          .toList(),
      cx: (j['cx'] as num).toDouble(),
      cy: (j['cy'] as num).toDouble(),
      bbox: (j['bbox'] as List).map((e) => (e as num).toDouble()).toList(),
      lat: (j['lat'] as num?)?.toDouble() ?? 0,
      lon: (j['lon'] as num?)?.toDouble() ?? 0,
    );
  }

  /// ম্যাপ কোঅর্ডিনেটে এই জেলার [Path] (একবার তৈরি করে ক্যাশ করা হয়)।
  Path? _cachedPath;
  Path get path {
    if (_cachedPath != null) return _cachedPath!;
    final p = Path();
    for (final ring in rings) {
      if (ring.length < 6) continue;
      p.moveTo(ring[0], ring[1]);
      for (var i = 2; i < ring.length; i += 2) {
        p.lineTo(ring[i], ring[i + 1]);
      }
      p.close();
    }
    return _cachedPath = p;
  }

  /// নাম দিয়ে সার্চ (বাংলা/ইংরেজি/বিভাগ)
  bool matches(String query) {
    final q = query.trim().toLowerCase().replaceAll(RegExp(r"[\s\-']"), '');
    if (q.isEmpty) return true;
    String n(String s) => s.toLowerCase().replaceAll(RegExp(r"[\s\-']"), '');
    return n(nameBn).contains(q) || n(nameEn).contains(q) || n(id).contains(q) || n(division).contains(q);
  }
}

/// পুরো ডেটাসেট (ম্যাপের মাপ + ৬৪ জেলা)
class DistrictsData {
  final double mapWidth;
  final double mapHeight;
  final List<District> districts;

  DistrictsData({required this.mapWidth, required this.mapHeight, required this.districts});

  factory DistrictsData.fromJson(Map<String, dynamic> j) {
    final meta = j['meta'] as Map<String, dynamic>;
    return DistrictsData(
      mapWidth: (meta['w'] as num).toDouble(),
      mapHeight: (meta['h'] as num).toDouble(),
      districts: (j['districts'] as List)
          .map((e) => District.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  District? byId(String? id) {
    if (id == null) return null;
    for (final d in districts) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<String> get divisions {
    final seen = <String>[];
    for (final d in districts) {
      if (!seen.contains(d.division)) seen.add(d.division);
    }
    return seen;
  }
}
