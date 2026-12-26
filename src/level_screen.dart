import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'level_service.dart';

String _short(int v) {
  String f(double x) => x.toStringAsFixed(1).replaceAll('.0', '');
  if (v >= 1000000000) return '${f(v / 1000000000)}b';
  if (v >= 1000000) return '${f(v / 1000000)}m';
  if (v >= 1000) return '${f(v / 1000)}k';
  return '$v';
}

class LevelScreen extends StatefulWidget {
  const LevelScreen({super.key});
  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  int tab = 0;
  final user = FirebaseAuth.instance.currentUser;
  late final stream = FirebaseFirestore.instance
      .collection('users')
      .doc(user?.uid)
      .snapshots();

  // Tamam jagah screenshot (720 chaurai) ke hisaab se hai.
  Widget _box(double l, double t, double w, double h, Widget c) =>
      Positioned(left: l, top: t - 80, width: w, height: h, child: c);

  Widget _text(String s, double size,
          {Alignment at = Alignment.centerLeft,
          FontWeight weight = FontWeight.w400}) =>
      Align(
        alignment: at,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(s,
              style: TextStyle(
                  color: Colors.white, fontSize: size, fontWeight: weight)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1916),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snap) {
            final d = snap.data?.data() ?? {};
            final (key, field, base) = kLevelKinds[tab];
            final exp = (d[field] as num?)?.toInt() ?? 0;
            final lv = levelFor(exp, base);
            final max = lv == kMaxLevel;
            final done = exp - levelTotal(lv, base);
            final need = base * (lv + 1);
            final saved = '${d['name'] ?? ''}'.trim();
            final name =
                saved.isNotEmpty ? saved : (user?.displayName ?? 'User');
            final photo = '${d['photoUrl'] ?? user?.photoURL ?? ''}';

            return SingleChildScrollView(
              child: FittedBox(
                fit: BoxFit.fitWidth,
                child: SizedBox(
                  width: 720,
                  height: 1135,
                  child: Stack(children: [
                    Positioned.fill(
                      child: Image.asset('lvbg_$key.png',
                          fit: BoxFit.fill, gaplessPlayback: true),
                    ),
                    _box(
                        86,
                        297,
                        88,
                        88,
                        CircleAvatar(
                          backgroundColor: const Color(0xFF7B1FA2),
                          foregroundImage:
                              photo.isEmpty ? null : NetworkImage(photo),
                          child: _text(
                              name.characters.first.toUpperCase(), 48,
                              at: Alignment.center),
                        )),
                    _box(225, 284, 240, 46,
                        _text(name, 40, weight: FontWeight.w700)),
                    _box(225, 328, 300, 28,
                        _text('ID: ${d['displayId'] ?? '...'}', 21)),
                    _box(362, 365, 92, 28,
                        _text('Lv$lv', 19, at: Alignment.center)),
                    _box(
                        360,
                        427,
                        296,
                        28,
                        _text(
                            max ? 'MAX' : '${_short(done)} / ${_short(need)} EXP',
                            21,
                            at: Alignment.centerRight)),
                    _box(
                        63,
                        464,
                        593,
                        19,
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: max ? 1 : (done / need).clamp(0.0, 1.0),
                            child: const ColoredBox(color: Color(0xFFFFE08A)),
                          ),
                        )),
                    _box(
                        63,
                        495,
                        420,
                        28,
                        _text(
                            max
                                ? 'Highest level reached'
                                : 'Need ${_short(need - done)} EXP to upgrade',
                            19)),
                    _box(
                        500,
                        495,
                        156,
                        28,
                        _text(max ? '' : 'Next: Lv${lv + 1}', 19,
                            at: Alignment.centerRight)),
                    // Back aur tabs: tasveer ke upar chhupe hue button
                    _box(16, 100, 80, 72,
                        GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.pop(context))),
                    for (var i = 0; i < 3; i++)
                      _box(148 + i * 150.0, 105, 150, 62,
                          GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => tab = i))),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
