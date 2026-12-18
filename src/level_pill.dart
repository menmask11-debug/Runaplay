// لیول کی گولی: تصویر (آئیکن + پٹی) ہو بہو ویسی ہی، صرف "LV 5" کا عدد کوڈ سے لکھا جاتا ہے۔
//
// تصویریں (lv_heart_bar.png, lv_gem_bar.png, lv_game_bar.png) اسی جگہ رکھیں
// جہاں mic_seat.png رکھی ہے، اور pubspec.yaml میں اسی طرح لکھیں۔
//
// استعمال:
//   LevelPill(kind: LevelKind.heart, level: 5)
//   LevelPill(kind: LevelKind.gem, level: user.level, height: 26)
import 'package:flutter/material.dart';

enum LevelKind { heart, gem, game }

class LevelPill extends StatelessWidget {
  final LevelKind kind;
  final int level;
  final double height;

  const LevelPill({
    super.key,
    required this.kind,
    required this.level,
    this.height = 30,
  });

  // تصویر کا اصل سائز 424 × 172 ہے؛ لکھائی والا حصہ x = 186 سے 352 تک
  static const double _imgW = 424;
  static const double _imgH = 172;
  static const double _textLeft = 186;
  static const double _textRight = 352;

  String get _asset {
    switch (kind) {
      case LevelKind.heart:
        return 'lv_heart_bar.png';
      case LevelKind.gem:
        return 'lv_gem_bar.png';
      case LevelKind.game:
        return 'lv_game_bar.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = height * _imgW / _imgH;
    final scale = w / _imgW;
    return SizedBox(
      width: w,
      height: height,
      child: Stack(
        children: [
          Image.asset(
            _asset,
            width: w,
            height: height,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
          ),
          Positioned(
            left: _textLeft * scale,
            width: (_textRight - _textLeft) * scale,
            top: 0,
            bottom: 0,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'LV $level',
                  maxLines: 1,
                  style: TextStyle(
                    color: const Color(0xFFFFEAD6),
                    fontWeight: FontWeight.w800,
                    fontSize: height * 0.45,
                    height: 1.0,
                    shadows: const [
                      Shadow(
                        color: Color(0x66000000),
                        blurRadius: 1,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
