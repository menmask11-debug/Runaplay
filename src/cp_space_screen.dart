import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const Color _bg = Color(0xFF3A0620);
const Color _cream = Color(0xFFFFF0E0);

// تصویریں 720 چوڑائی پر ہیں؛ ہر ناپ اسی حساب سے اسکیل ہوتا ہے
const List<(String, double, double)> _parts = [
  ('cp_banner.png', 0, 745),
  ('cp_timer.png', 745, 180),
  ('cp_bind.png', 925, 450),
  ('cp_1m.png', 1375, 685),
  ('cp_10m.png', 2060, 794),
];
const double _pageH = 2854;

/// Home اور Me → My Tool دونوں جگہ سے یہی فنکشن کال کریں۔
void openCpSpace(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CpSpaceScreen()),
  );
}

class CpSpaceScreen extends StatefulWidget {
  const CpSpaceScreen({super.key});

  @override
  State<CpSpaceScreen> createState() => _CpSpaceScreenState();
}

class _CpSpaceScreenState extends State<CpSpaceScreen> {
  Timer? _timer;
  Duration _left = Duration.zero;
  String _name = '';
  String _photo = '';

  @override
  void initState() {
    super.initState();
    _calc();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_calc);
    });
    _loadMe();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // مہینے کے آخر تک کاؤنٹ ڈاؤن
  void _calc() {
    final now = DateTime.now();
    _left = DateTime(now.year, now.month + 1, 1).difference(now);
  }

  Future<void> _loadMe() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    var name = (u.displayName ?? '').trim();
    var photo = u.photoURL ?? '';
    try {
      final d = (await FirebaseFirestore.instance
                  .collection('users')
                  .doc(u.uid)
                  .get())
              .data() ??
          {};
      final n = '${d['name'] ?? ''}'.trim();
      final p = '${d['photoUrl'] ?? ''}'.trim();
      if (n.isNotEmpty) name = n;
      if (p.isNotEmpty) photo = p;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _name = name;
      _photo = photo;
    });
  }

  void _snack(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Widget _at(double s, double x, double y, double w, double h, Widget child) =>
      Positioned(
          left: x * s, top: y * s, width: w * s, height: h * s, child: child);

  Widget _tap(VoidCallback onTap) =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap);

  Widget _text(String t, double size, {FontWeight w = FontWeight.w800}) => Text(t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: TextScaler.noScaling,
      style: TextStyle(color: _cream, fontSize: size, fontWeight: w));

  Widget _myAvatar(double s) {
    final initial =
        _name.isEmpty ? '?' : _name.characters.first.toUpperCase();
    final fallback = Container(
      color: const Color(0xFF7B1FA2),
      alignment: Alignment.center,
      child: _text(initial, 76 * s, w: FontWeight.w500),
    );
    if (_photo.isEmpty) return fallback;
    Widget broken(BuildContext c, Object e, StackTrace? st) => fallback;
    return _photo.startsWith('data:')
        ? Image.memory(
            base64Decode(_photo.substring(_photo.indexOf(',') + 1)),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: broken)
        : Image.network(_photo, fit: BoxFit.cover, errorBuilder: broken);
  }

  void _rules() {
    const rules = [
      ('How to bind the cp relationship?', true),
      ('1. Each user can only bind once', false),
      (
        '2. Initiate an invitation to a friend, and after the other party agrees, you will immediately become a cp; the other party will receive your wedding gift',
        false
      ),
      (
        '3. If the other party refuses, the gold coins used to initiate the invitation will be returned to your account',
        false
      ),
      (
        '4. If the other party does not respond within 24 hours, the invitation will automatically disappear and need to be re-initiated',
        false
      ),
      ('How to unbind cp?', true),
      (
        'Initiating a cancellation in the cp space will immediately terminate the cp relationship',
        false
      ),
      ('Note: The monthly CP value will be reset', false),
    ];
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (c) {
        // 650 x 790 فریم
        final s = (MediaQuery.of(c).size.width - 24) / 650;
        return Center(
          child: Material(
            type: MaterialType.transparency,
            child: SizedBox(
              width: 650 * s,
              height: 790 * s,
              child: Stack(children: [
                Positioned.fill(
                    child: Image.asset('cp_rules.png', fit: BoxFit.fill)),
                _at(
                  s,
                  90,
                  165,
                  470,
                  505,
                  SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                            child: _text('CP play instructions', 36 * s)),
                        SizedBox(height: 18 * s),
                        for (final r in rules)
                          Padding(
                            padding: EdgeInsets.only(bottom: 16 * s),
                            child: Text(r.$1,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                    color: _cream,
                                    fontSize: 24 * s,
                                    height: 1.35,
                                    fontWeight: r.$2
                                        ? FontWeight.w800
                                        : FontWeight.w400)),
                          ),
                        Center(
                          child: TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: _text('Close', 26 * s),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size.width / 720;
    final time = [
      _left.inDays,
      _left.inHours % 24,
      _left.inMinutes % 60,
      _left.inSeconds % 60,
    ];
    const timeX = [190.0, 302.0, 416.0, 528.0];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(children: [
          SingleChildScrollView(
            child: SizedBox(
              width: 720 * s,
              height: _pageH * s,
              child: Stack(children: [
                for (final p in _parts)
                  Positioned(
                    left: 0,
                    top: p.$2 * s,
                    width: 720 * s,
                    height: p.$3 * s + 1,
                    child: Image.asset(p.$1,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.medium),
                  ),
                _at(s, 565, 100, 155, 75, _tap(_rules)),
                for (var i = 0; i < 4; i++)
                  _at(s, timeX[i] - 55, 802, 110, 56,
                      Center(child: _text('${time[i]}', 46 * s))),
                _at(s, 82, 977, 154, 154,
                    ClipPath(clipper: _RoseCut(14, 133, s), child: _myAvatar(s))),
                _at(
                  s,
                  486,
                  977,
                  154,
                  154,
                  ClipPath(
                    clipper: _RoseCut(17, 133, s),
                    child: Container(
                      color: const Color(0xFFF2F2F2),
                      child:
                          Icon(Icons.person, size: 80 * s, color: Colors.grey),
                    ),
                  ),
                ),
                _at(s, 108, 1160, 200, 38,
                    _text(_name, 25 * s, w: FontWeight.w500)),
                _at(s, 150, 1250, 420, 85,
                    _tap(() => _snack('Bind CP is coming soon'))),
                _at(s, 170, 1915, 380, 75,
                    _tap(() => _snack('Reach 1M CP value to receive'))),
                _at(s, 170, 2640, 380, 75,
                    _tap(() => _snack('Reach 10M CP value to receive'))),
              ]),
            ),
          ),
          Positioned(
            left: 40 * s,
            top: MediaQuery.of(context).padding.top + 8,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Image.asset('cp_back.png', width: 64 * s, height: 64 * s),
            ),
          ),
        ]),
      ),
    );
  }
}

/// تصویر والے گلاب کو DP کے اوپر رہنے دیتا ہے
class _RoseCut extends CustomClipper<Path> {
  final double x, y, s; // گلاب کا مرکز، DP کے اندر
  const _RoseCut(this.x, this.y, this.s);

  @override
  Path getClip(Size size) => Path.combine(
        PathOperation.difference,
        Path()..addOval(Offset.zero & size),
        Path()
          ..addOval(Rect.fromCircle(center: Offset(x * s, y * s), radius: 35 * s)),
      );

  @override
  bool shouldReclip(_RoseCut old) => old.s != s || old.x != x || old.y != y;
}
