// Leaderboard: Room Gifts / Gifts Send / Gifts Received / Wealth Ranking
// Daily / Weekly / Monthly کا حساب users اور rooms کے 'rank' فیلڈ میں جمع ہوتا ہے۔
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// تینوں مدتوں کی کنجیاں (UTC، تاکہ ہر ملک میں دن ایک ہی وقت بدلے)
List<String> periodKeys() {
  final now = DateTime.now().toUtc();
  final monday = now.subtract(Duration(days: now.weekday - 1));
  String two(int n) => n.toString().padLeft(2, '0');
  return [
    'd${now.year}${two(now.month)}${two(now.day)}',
    'w${monday.year}${two(monday.month)}${two(monday.day)}',
    'm${now.year}${two(now.month)}',
  ];
}

/// ہر گفٹ کے بعد room.dart اسے بلاتا ہے
Future<void> addGiftToRanks({
  required String senderId,
  required String receiverId,
  required DocumentReference<Map<String, dynamic>> room,
  required int coins,
}) async {
  final users = FirebaseFirestore.instance.collection('users');
  Future<void> add(
      DocumentReference<Map<String, dynamic>> ref, String board) async {
    try {
      await ref.set({
        'rank': {
          for (final k in periodKeys()) '$board$k': FieldValue.increment(coins)
        }
      }, SetOptions(merge: true));
    } catch (_) {} // رینک نہ لکھا جائے تو بھی گفٹ چلا جاتا ہے
  }

  await Future.wait([
    add(users.doc(senderId), 's'),
    // receiver aur room ki ginti gift wali transaction (room.dart) mein hoti hai
    // اس روم میں کس نے کتنا بھیجا (Contribution Ranking)
    add(room.collection('contrib').doc(senderId), ''),
  ]);
}

/// ریچارج کے بعد: Billionaire رینک میں جمع کرتا ہے
Future<void> addRechargeToRanks(String userId, int coins) async {
  try {
    await FirebaseFirestore.instance.collection('users').doc(userId).set({
      'rank': {
        for (final k in periodKeys()) 'p$k': FieldValue.increment(coins)
      }
    }, SetOptions(merge: true));
  } catch (_) {} // رینک نہ لکھا جائے تو بھی ریچارج ہو جاتا ہے
}

const _gold = Color(0xFFFFD77A);
const _boards = [
  'Room Gifts',
  'Gifts Sent',
  'Gifts Received',
  'Billionaire'
];
const _periods = ['Daily', 'Weekly', 'Monthly'];

/// ہر ٹیب کا رنگ: (روشن، درمیانہ، گہرا)
const _themes = <(Color, Color, Color)>[
  (Color(0xFF3D7BFF), Color(0xFF12327A), Color(0xFF040C24)), // Room Gifts: نیلا
  (Color(0xFFFF9A2E), Color(0xFF7A3D0A), Color(0xFF241002)), // Gifts Send: نارنجی
  (Color(0xFF1FD672), Color(0xFF0B5F33), Color(0xFF021B0E)), // Received: سبز
  (Color(0xFFB14DFF), Color(0xFF4A148C), Color(0xFF14022B)), // Wealth: جامنی
];

class _Entry {
  final String name;
  final String photo;
  final int score;
  const _Entry(this.name, this.photo, this.score);
}

String _short(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  int _board = 0;
  int _period = 0;
  late Stream<List<_Entry>> _stream = _load();

  (Color, Color, Color) get _theme => _themes[_board];

  String _png(String part) =>
      'rank_${const ['blue', 'orange', 'green', 'purple'][_board]}_$part.png';

  Stream<List<_Entry>> _load() {
    final key =
        '${const ['g', 's', 'r', 'p'][_board]}${periodKeys()[_period]}';
    return FirebaseFirestore.instance
        .collection(_board == 0 ? 'rooms' : 'users')
        .orderBy('rank.$key', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map((doc) {
              final d = doc.data();
              String s(String k) => (d[k] ?? '').toString().trim();
              String first(List<String> keys, String fallback) {
                for (final k in keys) {
                  if (s(k).isNotEmpty) return s(k);
                }
                return fallback;
              }

              final score = (d['rank'] as Map?)?[key];
              return _Entry(
                _board == 0
                    ? first(['title'], 'Room')
                    : first(['name', 'displayName'], 'User'),
                first(['imageUrl', 'photoUrl', 'photoURL'], ''),
                score is num ? score.toInt() : 0,
              );
            }).toList());
  }

  void _select({int? board, int? period}) {
    setState(() {
      _board = board ?? _board;
      _period = period ?? _period;
      _stream = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.75),
            radius: 1.3,
            colors: [_theme.$1, _theme.$2, _theme.$3],
            stops: const [0.0, 0.4, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 544 / 108,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset(_png('head'), fit: BoxFit.fill),
                  Align(
                    alignment: const Alignment(-0.85, 0.75),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const SizedBox(width: 44, height: 44),
                    ),
                  ),
                ]),
              ),
              Row(
                children: [
                  for (var i = 0; i < _boards.length; i++)
                    Expanded(
                      child: InkWell(
                        onTap: () => _select(board: i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                  color:
                                      i == _board ? _gold : Colors.transparent,
                                  width: 3),
                            ),
                          ),
                          child: Text(_boards[i],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: i == _board ? _gold : Colors.white)),
                        ),
                      ),
                    ),
                ],
              ),
              _periodBar(),
              Expanded(
                child: StreamBuilder<List<_Entry>>(
                  key: ValueKey('$_board-$_period'),
                  stream: _stream,
                  builder: (context, snap) {
                    if (snap.hasError) return _note('${snap.error}');
                    if (!snap.hasData) {
                      return const Center(
                          child: CircularProgressIndicator(color: _gold));
                    }
                    final list = snap.data!;
                    if (list.isEmpty) return _note('No ranking yet');
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(12, 18, 12, 24),
                      children: [
                        _podium(list),
                        const SizedBox(height: 16),
                        for (var i = 3; i < list.length; i++)
                          _row(i + 1, list[i]),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _note(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
        ),
      );

  Widget _periodBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _theme.$3.withAlpha(180),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _gold, width: 1.5),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _periods.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => _select(period: i),
                child: Container(
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: i == _period
                        ? LinearGradient(
                            colors: [const Color(0xFFFFE9A8), _theme.$1])
                        : null,
                  ),
                  child: Text(_periods[i],
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: i == _period
                              ? _theme.$3
                              : Colors.white)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _photo(_Entry e, double size) {
    final fallback = Container(
      color: _theme.$2,
      alignment: Alignment.center,
      child: Icon(_board == 0 ? Icons.mic : Icons.person,
          color: _gold, size: size / 2),
    );
    Widget child = fallback;
    if (e.photo.startsWith('data:')) {
      try {
        child = Image.memory(
            base64Decode(e.photo.substring(e.photo.indexOf(',') + 1)),
            fit: BoxFit.cover,
            gaplessPlayback: true);
      } catch (_) {}
    } else if (e.photo.startsWith('http')) {
      child = Image.network(e.photo,
          fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
    }
    return ClipOval(child: SizedBox(width: size, height: size, child: child));
  }

  Widget _podium(List<_Entry> list) {
    // (chaurai, unchai, daire ka x, y, radius, naam wale dabbe ka top)
    Widget place(int rank, double w, double h, double cx, double cy, double r,
        double top) {
      if (list.length < rank) {
        return Expanded(flex: w.toInt(), child: const SizedBox());
      }
      final e = list[rank - 1];
      return Expanded(
        flex: w.toInt(),
        child: LayoutBuilder(builder: (context, c) {
          final k = c.maxWidth / w;
          return SizedBox(
            height: h * k,
            child: Stack(children: [
              Positioned(
                left: (cx - r) * k,
                top: (cy - r) * k,
                child: _photo(e, 2 * r * k),
              ),
              Positioned.fill(
                child: Image.asset(_png('f$rank'), fit: BoxFit.fill),
              ),
              Positioned(
                left: 14 * k,
                right: 14 * k,
                top: top * k,
                height: 29 * k,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 100),
                      child: Text(e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, color: Colors.white)),
                    ),
                    Text(_board == 3 ? '***' : _short(e.score),
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _gold)),
                  ]),
                ),
              ),
            ]),
          );
        }),
      );
    }

    return Column(children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          place(2, 139, 165, 69, 64, 42, 130),
          place(1, 167, 193, 82, 70, 52, 156),
          place(3, 132, 161, 65, 60, 41, 126),
        ],
      ),
      Image.asset(_png('stage'),
          width: double.infinity, fit: BoxFit.fitWidth),
    ]);
  }

  Widget _row(int rank, _Entry e) {
    return Container(
      height: 56,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        image: DecorationImage(
            image: AssetImage(_png('row')), fit: BoxFit.fill),
      ),
      child: LayoutBuilder(
        builder: (context, c) => Row(
          children: [
            SizedBox(
              width: c.maxWidth * 0.138,
              child: Text('$rank',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 4),
            _photo(e, 40),
            const SizedBox(width: 10),
            Expanded(
              child: Text(e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 15)),
            ),
            Text(_board == 3 ? '***' : _short(e.score),
                style: const TextStyle(
                    color: _gold, fontWeight: FontWeight.w800)),
            SizedBox(width: c.maxWidth * 0.11),
          ],
        ),
      ),
    );
  }
}
