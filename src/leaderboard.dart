// Leaderboard: Room Gifts / Gifts Send / Gifts Received / Wealth Ranking
// Daily / Weekly / Monthly کا حساب users اور rooms کے 'rank' فیلڈ میں جمع ہوتا ہے۔
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// تینوں مدتوں کی کنجیاں (UTC، تاکہ ہر ملک میں دن ایک ہی وقت بدلے)
List<String> _periodKeys() {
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
          for (final k in _periodKeys()) '$board$k': FieldValue.increment(coins)
        }
      }, SetOptions(merge: true));
    } catch (_) {} // رینک نہ لکھا جائے تو بھی گفٹ چلا جاتا ہے
  }

  await Future.wait([
    add(users.doc(senderId), 's'),
    add(users.doc(receiverId), 'r'),
    add(room, 'g'),
  ]);
}

const _gold = Color(0xFFFFD77A);
const _boards = [
  'Room Gifts',
  'Gifts Send',
  'Gifts Received',
  'Wealth Ranking'
];
const _periods = ['Daily', 'Weekly', 'Monthly'];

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

  Stream<List<_Entry>> _load() {
    final wealth = _board == 3;
    final key = wealth
        ? ''
        : '${const ['g', 's', 'r'][_board]}${_periodKeys()[_period]}';
    final field = wealth ? 'coins' : 'rank.$key';
    return FirebaseFirestore.instance
        .collection(_board == 0 ? 'rooms' : 'users')
        .orderBy(field, descending: true)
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

              final score = wealth
                  ? d['coins']
                  : (d['rank'] as Map?)?[key];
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A1206), Color(0xFF8A3A0E), Color(0xFF3B0A0A)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  const BackButton(color: Colors.white),
                  const Expanded(
                    child: Text('Leaderboard',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 48),
                ],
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
              if (_board != 3) _periodBar(),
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
        color: const Color(0x66200800),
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
                        ? const LinearGradient(
                            colors: [Color(0xFFFFE9A8), Color(0xFFD9861F)])
                        : null,
                  ),
                  child: Text(_periods[i],
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: i == _period
                              ? const Color(0xFF4A1A00)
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
      color: const Color(0xFF5B2410),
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
    Widget place(int rank, Color color) {
      if (list.length < rank) return const Expanded(child: SizedBox());
      final e = list[rank - 1];
      final size = rank == 1 ? 96.0 : 76.0;
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.diamond, color: color, size: rank == 1 ? 30 : 22),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                    colors: [Colors.white, color, const Color(0xFF8A4B00)]),
                boxShadow: [BoxShadow(color: color, blurRadius: 16)],
              ),
              child: _photo(e, size),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0D6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color, width: 2),
              ),
              child: Column(
                children: [
                  Text('TOP $rank',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF7A2E00))),
                  Text(e.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xFF3A1206))),
                  Text('🔥 ${_short(e.score)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFA8320F))),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        place(2, const Color(0xFF8FB4FF)),
        place(1, const Color(0xFFFFB52E)),
        place(3, const Color(0xFFFF7A6B)),
      ],
    );
  }

  Widget _row(int rank, _Entry e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
            colors: [Color(0xFF9A4A10), Color(0xFF4A1A06)]),
        border: Border.all(color: _gold, width: 1.5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(rank.toString().padLeft(2, '0'),
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          _photo(e, 46),
          const SizedBox(width: 10),
          Expanded(
            child: Text(e.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 15)),
          ),
          Text('🔥 ${_short(e.score)}',
              style:
                  const TextStyle(color: _gold, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
