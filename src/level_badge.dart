import 'package:flutter/material.dart';

class _Tier {
  final String gemAsset;
  final List<Color> pill;
  const _Tier(this.gemAsset, this.pill);
}

const _tiers = [
  // LV 0-9: gold gem, red pill
  _Tier('assets/level_badges/gem_gold.png',
      [Color(0xFFF03530), Color(0xFFEE3530)]),
  // LV 10-19: pink heart gem, purple -> orange pill
  _Tier('assets/level_badges/gem_pink.png',
      [Color(0xFF7E30B7), Color(0xFFD6936B)]),
  // LV 20+: blue gem, purple -> lavender pill
  _Tier('assets/level_badges/gem_blue.png',
      [Color(0xFF7E32C8), Color(0xFFD3A1E5)]),
];

class LevelBadge extends StatelessWidget {
  final int level;
  final double height;

  const LevelBadge({super.key, required this.level, this.height = 24});

  _Tier get _tier => level >= 20
      ? _tiers[2]
      : level >= 10
          ? _tiers[1]
          : _tiers[0];

  @override
  Widget build(BuildContext context) {
    final t = _tier;
    final gem = height * 1.35;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        Container(
          height: height,
          margin: EdgeInsets.only(left: gem * 0.5),
          padding: EdgeInsets.only(left: gem * 0.62, right: height * 0.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height / 2),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: t.pill,
            ),
          ),
          child: Text(
            'LV $level',
            style: TextStyle(
              color: const Color(0xFFFFEFD6),
              fontWeight: FontWeight.w800,
              fontSize: height * 0.52,
              height: 1.0,
            ),
          ),
        ),
        Positioned(
          left: 0,
          child: Image.asset(t.gemAsset, width: gem, height: gem),
        ),
      ],
    );
  }
}
