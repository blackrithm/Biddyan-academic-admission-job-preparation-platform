import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/district.dart';

/// জেলার ডেটা লোড করার রিপোজিটরি।
///
/// নিজের ডেটা বসাতে চাইলে শুধু `assets/district_map/districts.json` ফাইলটি
/// বদলে দিলেই হবে — অ্যাপের কোড বদলাতে হবে না।
class DistrictRepository {
  static const _asset = 'assets/district_map/districts.json';

  DistrictsData? _cacheData;

  Future<DistrictsData> load() async {
    if (_cacheData != null) return _cacheData!;
    final raw = await rootBundle.loadString(_asset);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return _cacheData = DistrictsData.fromJson(json);
  }
}
