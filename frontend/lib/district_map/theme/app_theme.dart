import 'package:flutter/material.dart';

/// অ্যাপের রঙ ও থিম (ওয়েব ডেমোর সাথে মিলিয়ে)
class AppColors {
  static const ink = Color(0xFF0F1C17);
  static const inkSoft = Color(0xFF41544C);
  static const muted = Color(0xFF6B7F76);
  static const paper = Color(0xFFF4F6F2);
  static const card = Colors.white;
  static const green = Color(0xFF0B6B4F);
  static const greenDark = Color(0xFF08422F);
  static const greenSoft = Color(0xFFE7F2EC);
  static const red = Color(0xFFD7263D);
  static const line = Color(0xFFE2E8E3);

  /// বিভাগ অনুযায়ী হালকা রঙ (ম্যাপের ফিল)
  static const divisionLight = <String, Color>{
    'ঢাকা বিভাগ': Color(0xFF8EC9A8),
    'চট্টগ্রাম বিভাগ': Color(0xFFA9C9E6),
    'রাজশাহী বিভাগ': Color(0xFFF0C48A),
    'খুলনা বিভাগ': Color(0xFF9FD0CF),
    'বরিশাল বিভাগ': Color(0xFFC8B6E2),
    'সিলেট বিভাগ': Color(0xFFA9D5A1),
    'রংপুর বিভাগ': Color(0xFFE8B7B7),
    'ময়মনসিংহ বিভাগ': Color(0xFFE3D18B),
  };

  /// বিভাগ অনুযায়ী গাঢ় রঙ (অ্যাকসেন্ট/ব্যাজ)
  static const divisionDark = <String, Color>{
    'ঢাকা বিভাগ': Color(0xFF2F7D55),
    'চট্টগ্রাম বিভাগ': Color(0xFF2C6494),
    'রাজশাহী বিভাগ': Color(0xFFA86A1F),
    'খুলনা বিভাগ': Color(0xFF1F6F6D),
    'বরিশাল বিভাগ': Color(0xFF6B4F9E),
    'সিলেট বিভাগ': Color(0xFF3C7A34),
    'রংপুর বিভাগ': Color(0xFF9B3F3F),
    'ময়মনসিংহ বিভাগ': Color(0xFF8A7420),
  };

  static Color light(String division) =>
      divisionLight[division] ?? const Color(0xFFBFD3C7);
  static Color dark(String division) =>
      divisionDark[division] ?? green;
}

class AppTheme {
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.green,
        primary: AppColors.green,
        surface: AppColors.card,
      ),
      scaffoldBackgroundColor: AppColors.paper,
      fontFamily: 'NotoSansBengali',
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      dividerColor: AppColors.line,
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.line),
        labelStyle: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.green, width: 1.4),
        ),
      ),
    );
  }
}
