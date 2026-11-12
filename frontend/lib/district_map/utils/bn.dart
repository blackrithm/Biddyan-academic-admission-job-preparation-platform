/// বাংলা সংখ্যা ও ফরম্যাটিং হেল্পার
library;

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// ইংরেজি অঙ্ক → বাংলা অঙ্ক
String toBn(Object? value) {
  if (value == null) return '—';
  return value.toString().split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? c : _bnDigits[i];
  }).join();
}

/// ভারতীয় রীতিতে হাজার আলাদা করা: ২০৫১৭৩৬১ → ২,০৫,১৭,৩৬১
String _groupIndian(int n) {
  final s = n.abs().toString();
  if (s.length <= 3) return '${n < 0 ? '-' : ''}$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${n < 0 ? '-' : ''}${parts.join(',')},$last3';
}

/// পূর্ণসংখ্যা → বাংলা হরফে কমা-সহ
String fmtInt(num? v) => v == null ? '—' : toBn(_groupIndian(v.round()));

/// দশমিক সংখ্যা → বাংলা হরফে (সর্বোচ্চ ২ দশমিক ঘর)
String fmtDec(num? v) {
  if (v == null) return '—';
  final s = v == v.roundToDouble()
      ? _groupIndian(v.round())
      : '${_groupIndian(v.floor())}.${v.toStringAsFixed(2).split('.').last.replaceAll(RegExp(r'0+$'), '')}';
  return toBn(s);
}

/// শতাংশ
String fmtPct(num? v) => v == null ? '—' : '${fmtDec(v)}%';
