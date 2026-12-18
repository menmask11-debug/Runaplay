import 'package:flutter/material.dart';

import 'level_pill.dart';

/// لیول کی گولی۔ پہلے کی طرح لیول کی قدر سے ڈیزائن بدلتا ہے:
///   LV 0-9   : سرخ ہیرا
///   LV 10-19 : گلابی دل (جامنی -> سنہری پٹی)
///   LV 20+   : نیلا گیم پیڈ (جامنی -> لیوینڈر پٹی)
/// تصویریں اب pubspec.yaml میں درج lv_gem_bar.png، lv_heart_bar.png اور
/// lv_game_bar.png سے آتی ہیں (assets/level_badges والا راستہ اب ضروری نہیں)۔
class LevelBadge extends StatelessWidget {
  final int level;
  final double height;

  const LevelBadge({super.key, required this.level, this.height = 24});

  LevelKind get _kind => level >= 20
      ? LevelKind.game
      : level >= 10
          ? LevelKind.heart
          : LevelKind.gem;

  @override
  Widget build(BuildContext context) {
    // پرانے height کا مطلب صرف پٹی کی اونچائی تھا؛ نئی تصویر میں آئیکن بھی
    // شامل ہے، اس لیے اونچائی کو تقریباً 1.5 گنا کر کے وہی ناپ رکھا ہے۔
    return LevelPill(kind: _kind, level: level, height: height * 1.5);
  }
}
